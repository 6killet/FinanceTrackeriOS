create extension if not exists pgcrypto;

create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    language text,
    timezone text,
    base_currency text,
    onboarding_completed boolean not null default false
);

create table if not exists public.accounts (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    name text not null check (char_length(name) <= 20),
    currency text not null,
    sort_order int not null default 0,
    is_archived boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    deleted_at timestamptz
);

create table if not exists public.categories (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    name text not null check (char_length(name) <= 24),
    kind text not null check (kind in ('expense', 'income', 'both')),
    icon text,
    sort_order int not null default 0,
    is_system boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    deleted_at timestamptz
);

create table if not exists public.category_aliases (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    category_id uuid not null references public.categories(id) on delete cascade,
    alias_text text not null check (char_length(alias_text) <= 80),
    normalized_text text not null check (char_length(normalized_text) <= 80),
    language_code text,
    priority int not null default 0,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table if not exists public.transactions (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    account_id uuid references public.accounts(id),
    type text not null check (type in ('expense', 'income')),
    amount numeric(12, 2) not null check (amount > 0 and amount <= 999999999),
    currency text not null,
    category_id uuid references public.categories(id),
    note text check (char_length(note) <= 200),
    raw_input text check (char_length(raw_input) <= 300),
    occurred_at timestamptz not null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    deleted_at timestamptz,
    client_idempotency_key text not null,
    sync_status text not null default 'synced',
    source text not null default 'manual'
);

create table if not exists public.streaks (
    user_id uuid primary key references auth.users(id) on delete cascade,
    current_count int not null default 0,
    best_count int not null default 0,
    last_activity_date date,
    updated_at timestamptz not null default now()
);

create unique index if not exists accounts_user_id_name_active_unique
    on public.accounts (user_id, name)
    where deleted_at is null;

create unique index if not exists categories_user_id_name_kind_active_unique
    on public.categories (user_id, name, kind)
    where deleted_at is null;

create unique index if not exists transactions_user_id_client_idempotency_key_unique
    on public.transactions (user_id, client_idempotency_key);

create index if not exists transactions_user_id_occurred_at_desc_idx
    on public.transactions (user_id, occurred_at desc);

create index if not exists transactions_user_id_created_at_desc_idx
    on public.transactions (user_id, created_at desc);

create index if not exists transactions_user_id_deleted_at_idx
    on public.transactions (user_id, deleted_at);

create index if not exists transactions_user_id_sync_status_idx
    on public.transactions (user_id, sync_status);

create index if not exists accounts_user_id_deleted_at_idx
    on public.accounts (user_id, deleted_at);

create index if not exists categories_user_id_deleted_at_idx
    on public.categories (user_id, deleted_at);

create index if not exists category_aliases_user_id_normalized_text_idx
    on public.category_aliases (user_id, normalized_text);

create or replace function public.update_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

create or replace function public.enforce_accounts_limit()
returns trigger
language plpgsql
as $$
declare
    active_count int;
    excluded_id uuid;
begin
    if new.deleted_at is not null or new.is_archived then
        return new;
    end if;

    if tg_op = 'UPDATE' then
        excluded_id := old.id;
    end if;

    select count(*)
    into active_count
    from public.accounts
    where user_id = new.user_id
      and deleted_at is null
      and is_archived = false
      and (excluded_id is null or id <> excluded_id);

    if active_count >= 6 then
        raise exception 'Active accounts limit exceeded: maximum 6 active accounts per user';
    end if;

    return new;
end;
$$;

create or replace function public.enforce_categories_limit()
returns trigger
language plpgsql
as $$
declare
    active_count int;
    excluded_id uuid;
begin
    if new.deleted_at is not null then
        return new;
    end if;

    if tg_op = 'UPDATE' then
        excluded_id := old.id;
    end if;

    select count(*)
    into active_count
    from public.categories
    where user_id = new.user_id
      and deleted_at is null
      and (excluded_id is null or id <> excluded_id);

    if active_count >= 20 then
        raise exception 'Active categories limit exceeded: maximum 20 active categories per user';
    end if;

    return new;
end;
$$;

create or replace function public.enforce_category_aliases_limit_and_owner()
returns trigger
language plpgsql
as $$
declare
    aliases_count int;
    excluded_id uuid;
begin
    if not exists (
        select 1
        from public.categories
        where id = new.category_id
          and user_id = new.user_id
          and deleted_at is null
    ) then
        raise exception 'Invalid category_alias: category must belong to the same user and be active';
    end if;

    if tg_op = 'UPDATE' then
        excluded_id := old.id;
    end if;

    select count(*)
    into aliases_count
    from public.category_aliases
    where user_id = new.user_id
      and (excluded_id is null or id <> excluded_id);

    if aliases_count >= 1000 then
        raise exception 'Category aliases limit exceeded: maximum 1000 aliases per user';
    end if;

    return new;
end;
$$;

create or replace function public.enforce_transaction_rules()
returns trigger
language plpgsql
as $$
declare
    period_count int;
    excluded_id uuid;
begin
    if tg_op = 'UPDATE' and new.client_idempotency_key <> old.client_idempotency_key then
        raise exception 'client_idempotency_key cannot be changed after insert';
    end if;

    if new.account_id is not null and not exists (
        select 1
        from public.accounts
        where id = new.account_id
          and user_id = new.user_id
          and deleted_at is null
    ) then
        raise exception 'Invalid transaction: account must belong to the same user and be active';
    end if;

    if new.category_id is not null and not exists (
        select 1
        from public.categories
        where id = new.category_id
          and user_id = new.user_id
          and deleted_at is null
    ) then
        raise exception 'Invalid transaction: category must belong to the same user and be active';
    end if;

    if new.deleted_at is not null then
        return new;
    end if;

    if tg_op = 'UPDATE' then
        excluded_id := old.id;
    end if;

    select count(*)
    into period_count
    from public.transactions
    where user_id = new.user_id
      and deleted_at is null
      and occurred_at >= date_trunc('day', new.occurred_at)
      and occurred_at < date_trunc('day', new.occurred_at) + interval '1 day'
      and (excluded_id is null or id <> excluded_id);

    if period_count >= 50 then
        raise exception 'Daily transactions limit exceeded: maximum 50 active transactions per day';
    end if;

    select count(*)
    into period_count
    from public.transactions
    where user_id = new.user_id
      and deleted_at is null
      and occurred_at >= date_trunc('hour', new.occurred_at)
      and occurred_at < date_trunc('hour', new.occurred_at) + interval '1 hour'
      and (excluded_id is null or id <> excluded_id);

    if period_count >= 20 then
        raise exception 'Hourly transactions limit exceeded: maximum 20 active transactions per hour';
    end if;

    select count(*)
    into period_count
    from public.transactions
    where user_id = new.user_id
      and deleted_at is null
      and occurred_at >= date_trunc('minute', new.occurred_at)
      and occurred_at < date_trunc('minute', new.occurred_at) + interval '1 minute'
      and (excluded_id is null or id <> excluded_id);

    if period_count >= 5 then
        raise exception 'Minute transactions limit exceeded: maximum 5 active transactions per minute';
    end if;

    return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
    before update on public.profiles
    for each row
    execute function public.update_updated_at();

drop trigger if exists accounts_set_updated_at on public.accounts;
create trigger accounts_set_updated_at
    before update on public.accounts
    for each row
    execute function public.update_updated_at();

drop trigger if exists categories_set_updated_at on public.categories;
create trigger categories_set_updated_at
    before update on public.categories
    for each row
    execute function public.update_updated_at();

drop trigger if exists category_aliases_set_updated_at on public.category_aliases;
create trigger category_aliases_set_updated_at
    before update on public.category_aliases
    for each row
    execute function public.update_updated_at();

drop trigger if exists transactions_set_updated_at on public.transactions;
create trigger transactions_set_updated_at
    before update on public.transactions
    for each row
    execute function public.update_updated_at();

drop trigger if exists streaks_set_updated_at on public.streaks;
create trigger streaks_set_updated_at
    before update on public.streaks
    for each row
    execute function public.update_updated_at();

drop trigger if exists accounts_limit_guard on public.accounts;
create trigger accounts_limit_guard
    before insert or update on public.accounts
    for each row
    execute function public.enforce_accounts_limit();

drop trigger if exists categories_limit_guard on public.categories;
create trigger categories_limit_guard
    before insert or update on public.categories
    for each row
    execute function public.enforce_categories_limit();

drop trigger if exists category_aliases_limit_and_owner_guard on public.category_aliases;
create trigger category_aliases_limit_and_owner_guard
    before insert or update on public.category_aliases
    for each row
    execute function public.enforce_category_aliases_limit_and_owner();

drop trigger if exists transactions_rules_guard on public.transactions;
create trigger transactions_rules_guard
    before insert or update on public.transactions
    for each row
    execute function public.enforce_transaction_rules();

alter table public.profiles enable row level security;
alter table public.accounts enable row level security;
alter table public.categories enable row level security;
alter table public.category_aliases enable row level security;
alter table public.transactions enable row level security;
alter table public.streaks enable row level security;

drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own
    on public.profiles
    for select
    using (id = auth.uid());

drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own
    on public.profiles
    for insert
    with check (id = auth.uid());

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own
    on public.profiles
    for update
    using (id = auth.uid())
    with check (id = auth.uid());

drop policy if exists profiles_delete_own on public.profiles;
create policy profiles_delete_own
    on public.profiles
    for delete
    using (id = auth.uid());

drop policy if exists accounts_select_own on public.accounts;
create policy accounts_select_own
    on public.accounts
    for select
    using (user_id = auth.uid());

drop policy if exists accounts_insert_own on public.accounts;
create policy accounts_insert_own
    on public.accounts
    for insert
    with check (user_id = auth.uid());

drop policy if exists accounts_update_own on public.accounts;
create policy accounts_update_own
    on public.accounts
    for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid());

drop policy if exists accounts_delete_own on public.accounts;
create policy accounts_delete_own
    on public.accounts
    for delete
    using (user_id = auth.uid());

drop policy if exists categories_select_own on public.categories;
create policy categories_select_own
    on public.categories
    for select
    using (user_id = auth.uid());

drop policy if exists categories_insert_own on public.categories;
create policy categories_insert_own
    on public.categories
    for insert
    with check (user_id = auth.uid());

drop policy if exists categories_update_own on public.categories;
create policy categories_update_own
    on public.categories
    for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid());

drop policy if exists categories_delete_own on public.categories;
create policy categories_delete_own
    on public.categories
    for delete
    using (user_id = auth.uid());

drop policy if exists category_aliases_select_own on public.category_aliases;
create policy category_aliases_select_own
    on public.category_aliases
    for select
    using (user_id = auth.uid());

drop policy if exists category_aliases_insert_own on public.category_aliases;
create policy category_aliases_insert_own
    on public.category_aliases
    for insert
    with check (user_id = auth.uid());

drop policy if exists category_aliases_update_own on public.category_aliases;
create policy category_aliases_update_own
    on public.category_aliases
    for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid());

drop policy if exists category_aliases_delete_own on public.category_aliases;
create policy category_aliases_delete_own
    on public.category_aliases
    for delete
    using (user_id = auth.uid());

drop policy if exists transactions_select_own on public.transactions;
create policy transactions_select_own
    on public.transactions
    for select
    using (user_id = auth.uid());

drop policy if exists transactions_insert_own on public.transactions;
create policy transactions_insert_own
    on public.transactions
    for insert
    with check (user_id = auth.uid());

drop policy if exists transactions_update_own on public.transactions;
create policy transactions_update_own
    on public.transactions
    for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid());

drop policy if exists transactions_delete_own on public.transactions;
create policy transactions_delete_own
    on public.transactions
    for delete
    using (user_id = auth.uid());

drop policy if exists streaks_select_own on public.streaks;
create policy streaks_select_own
    on public.streaks
    for select
    using (user_id = auth.uid());

drop policy if exists streaks_insert_own on public.streaks;
create policy streaks_insert_own
    on public.streaks
    for insert
    with check (user_id = auth.uid());

drop policy if exists streaks_update_own on public.streaks;
create policy streaks_update_own
    on public.streaks
    for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid());

drop policy if exists streaks_delete_own on public.streaks;
create policy streaks_delete_own
    on public.streaks
    for delete
    using (user_id = auth.uid());
