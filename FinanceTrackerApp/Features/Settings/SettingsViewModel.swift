import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case russian = "ru"
    case english = "en"
    case thai = "th"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .russian:
            return "Русский"
        case .english:
            return "English"
        case .thai:
            return "ไทย"
        }
    }

    var nativeSubtitle: String {
        switch self {
        case .russian:
            return "Русский интерфейс"
        case .english:
            return "English interface"
        case .thai:
            return "อินเทอร์เฟซภาษาไทย"
        }
    }

    static func make(rawValue: String) -> AppLanguage {
        AppLanguage(rawValue: rawValue) ?? .english
    }

    var copy: AppCopy {
        AppCopy(language: self)
    }
}

enum HomeStreakStyle: String, CaseIterable, Identifiable {
    case original
    case compact
    case focus

    var id: String { rawValue }

    func title(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.original, .russian): return "Оригинальный"
        case (.original, .english): return "Original"
        case (.original, .thai): return "ต้นฉบับ"
        case (.compact, .russian): return "Компактный"
        case (.compact, .english): return "Compact"
        case (.compact, .thai): return "กะทัดรัด"
        case (.focus, .russian): return "Фокус"
        case (.focus, .english): return "Focus"
        case (.focus, .thai): return "โฟกัส"
        }
    }

    static func make(rawValue: String) -> HomeStreakStyle {
        HomeStreakStyle(rawValue: rawValue) ?? .original
    }
}

enum AppNotificationKind: String {
    case dailySave = "daily_save"
    case latePressure = "late_pressure"
    case winProgress = "win_progress"
}

enum AppNotificationWinEvent {
    case streak(Int)
    case threeEntriesToday
    case threeActiveDaysInSeven
}

struct AppCopy {
    let language: AppLanguage

    private enum IgguCopyState {
        case none
        case first
        case few
        case many
    }

    var daysInRow: String {
        switch language {
        case .russian: return "дней подряд"
        case .english: return "days in a row"
        case .thai: return "วันต่อเนื่อง"
        }
    }

    var persistenceFailureTitle: String {
        switch language {
        case .russian: return "Не удалось открыть данные"
        case .english: return "Unable to open your data"
        case .thai: return "ไม่สามารถเปิดข้อมูลของคุณได้"
        }
    }

    var persistenceFailureMessage: String {
        switch language {
        case .russian: return "Приложение остановило запуск в безопасном режиме, чтобы не потерять записи. Перезапусти приложение и проверь свободное место на устройстве."
        case .english: return "The app stopped in a safe mode so your entries are not silently lost. Relaunch the app and check that your device has free storage."
        case .thai: return "แอปหยุดอยู่ในโหมดปลอดภัยเพื่อไม่ให้ข้อมูลหายแบบเงียบ ๆ ลองเปิดแอปใหม่และตรวจสอบว่ามีพื้นที่ว่างบนอุปกรณ์เพียงพอ"
        }
    }

    var notificationsDisabledTitle: String {
        switch language {
        case .russian: return "Уведомления выключены в iPhone Settings"
        case .english: return "Notifications are disabled in iPhone Settings"
        case .thai: return "การแจ้งเตือนถูกปิดไว้ใน Settings ของ iPhone"
        }
    }

    var notificationsDisabledMessage: String {
        switch language {
        case .russian: return "Чтобы напоминания работали, открой Settings > Notifications и разреши их для приложения."
        case .english: return "To receive reminders, open Settings > Notifications and allow them for the app."
        case .thai: return "หากต้องการรับการเตือน ให้เปิด Settings > Notifications แล้วอนุญาตการแจ้งเตือนสำหรับแอปนี้"
        }
    }

    var openSystemSettings: String {
        switch language {
        case .russian: return "Открыть Settings"
        case .english: return "Open Settings"
        case .thai: return "เปิด Settings"
        }
    }

    var feedbackTitle: String {
        switch language {
        case .russian: return "Feedback"
        case .english: return "Feedback"
        case .thai: return "Feedback"
        }
    }

    var feedbackInstructionTitle: String {
        switch language {
        case .russian: return "Отправить отзыв через TestFlight"
        case .english: return "Send feedback through TestFlight"
        case .thai: return "ส่งฟีดแบ็กผ่าน TestFlight"
        }
    }

    var feedbackInstructionBody: String {
        switch language {
        case .russian: return "Открой TestFlight, выбери Finance Tracker и нажми Send Beta Feedback. Лучше приложить скриншот и коротко описать, что произошло."
        case .english: return "Open TestFlight, select Finance Tracker, and tap Send Beta Feedback. A screenshot plus a short note works best."
        case .thai: return "เปิด TestFlight เลือก Finance Tracker แล้วแตะ Send Beta Feedback ควรแนบภาพหน้าจอพร้อมคำอธิบายสั้น ๆ"
        }
    }

    var streakCardTitle: String {
        switch language {
        case .russian: return "Дни подряд"
        case .english: return "Days in a row"
        case .thai: return "วันต่อเนื่อง"
        }
    }

    func igguDailyMessage(dayNumber: Int, totalTransactions: Int, todayEntriesCount: Int) -> String {
        let state = igguState(todayEntriesCount: todayEntriesCount)

        if dayNumber == 11, todayEntriesCount > 0 {
            return quickGestureTutorialIgguMessage
        }

        if dayNumber <= 1 {
            if totalTransactions == 0 {
                switch language {
                case .russian:
                    return "Привет! Я игуана Иггу! Мы с тобой возьмем деньги под контроль — а то они слишком свободно гуляют."
                case .english:
                    return "Hi! I am Igu the iguana! We will get your money under control, because it roams around far too freely."
                case .thai:
                    return "สวัสดี! ฉันคืออีกู อิกัวนา! เราจะช่วยกันคุมเงินของคุณ เพราะตอนนี้มันออกไปเดินเล่นอิสระเกินไปแล้ว"
                }
            }

            switch language {
            case .russian:
                return "Отлично. Теперь ты знаешь хотя бы одну трату. Завтра добавим еще."
            case .english:
                return "Nice. Now you know at least one expense. Tomorrow we add one more."
            case .thai:
                return "ดีมาก ตอนนี้คุณรู้แล้วอย่างน้อยหนึ่งรายจ่าย พรุ่งนี้ค่อยเพิ่มอีก"
            }
        }

        switch language {
        case .russian:
            switch dayNumber {
            case 2:
                switch state {
                case .none: return "Мы только начали, но без записи не начнем. Запиши, куда ушли деньги сегодня."
                case .first: return "Вот теперь начали! Сохраняй серию и записывай траты — кошелек скажет спасибо."
                case .few: return "Хороший старт! Есть потенциал... если не сольешь завтра. Главное — постоянство."
                case .many: return "Тратить ты умеешь, вижу. Осталось научиться сохранять."
                }
            case 3:
                switch state {
                case .none: return "Вчера был старт. Сегодня — продолжение. Сделай запись и держи серию."
                case .first: return "Мы в игре. Загляни в Картину — там уже есть на что посмотреть."
                case .few: return "Больше одной записи — уже контроль. Продолжай."
                case .many: return "Неплохой разгон. Скоро поймем, куда утекают деньги."
                }
            case 4:
                switch state {
                case .none: return "Давай без пауз. Сделай запись."
                case .first: return "Посмотрим, сможешь ли довести это до привычки."
                case .few: return "Для четвертого дня — отлично. Держи темп."
                case .many: return "Много записей — это хорошо. Значит, начнешь понимать."
                }
            case 5:
                switch state {
                case .none: return "Мини-юбилей. Отметим записью?"
                case .first: return "Мы в игре. Загляни в Картину — там подарок."
                case .few: return "Чувствуешь контроль?"
                case .many: return "Вот это уровень. Продолжай."
                }
            case 6:
                switch state {
                case .none: return "Главное - постоянство! И постоянно делать записи тоже. Сделай запись!"
                case .first: return "Это точно первая трата сегодня? Или ты что-то забыл?"
                case .few: return "Все записал? Нужно все записать!"
                case .many: return "Можешь собой гордиться!"
                }
            case 7:
                switch state {
                case .none: return "Неделя почти есть. Но без записи — нет."
                case .first: return "7 дней подряд. Загляни в Картину — там сюрприз."
                case .few: return "Можешь показать свой счетчик записей из Картины друзьям, вот они обзавидуются!"
                case .many: return "Ты машина. Уже видишь, куда уходят деньги?"
                }
            case 8:
                switch state {
                case .none: return "Держим Дни подряд, делаем записи, не задерживаемся!"
                case .first: return "Какой молодец! С началом второй недели тебя!"
                case .few: return "Я начал что-то понимать про тебя... Ты сможешь контролировать свои деньги!"
                case .many: return "Мое почтение, Ваши записи радуют меня!"
                }
            case 9:
                switch state {
                case .none: return "Уже почти ДЕСЯТЬ дней ты делаешь записи. Делай дальше!"
                case .first: return "Умничка! Завтра тоже нужно будет записать все траты"
                case .few: return "Еще чуть-чуть — и привычка"
                case .many: return "Ты слишком хорош"
                }
            case 10:
                switch state {
                case .none: return "Без записи — без поздравлений."
                case .first: return "10 дней. В Картине новая карточка."
                case .few: return "Десятый день мы держим темп!"
                case .many: return "Твоя привычка заставит любого ужаснуться!"
                }
            default:
                return randomizedIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
            }
        case .english:
            switch dayNumber {
            case 2:
                switch state {
                case .none: return "We just started, but without an entry we do not really start. Log where the money went today."
                case .first: return "Now we have really started! Keep the streak and log your spending — your wallet will appreciate it."
                case .few: return "Good start! There is potential here... if you do not bail tomorrow. Consistency matters."
                case .many: return "You clearly know how to spend. Now we just need to learn how to keep it."
                }
            case 3:
                switch state {
                case .none: return "Yesterday was the start. Today is the continuation. Add an entry and keep the streak alive."
                case .first: return "We are in the game. Check Picture — there is already something to see."
                case .few: return "More than one entry means control already. Keep going."
                case .many: return "Nice momentum. Soon we will see where the money leaks."
                }
            case 4:
                switch state {
                case .none: return "No pauses. Add an entry."
                case .first: return "Let us see whether you can turn this into a habit."
                case .few: return "For day four, that is great. Keep the pace."
                case .many: return "A lot of entries is good. It means you will start to understand."
                }
            case 5:
                switch state {
                case .none: return "Mini anniversary. Shall we celebrate with an entry?"
                case .first: return "We are in the game. Check Picture — there is a gift there."
                case .few: return "Can you feel the control?"
                case .many: return "That is a level. Keep going."
                }
            case 6:
                switch state {
                case .none: return "Consistency matters! And that means logging entries too. Add an entry!"
                case .first: return "Was that really your first expense today? Or did you forget something?"
                case .few: return "Did you log everything? Everything should be logged!"
                case .many: return "You can be proud of yourself!"
                }
            case 7:
                switch state {
                case .none: return "The week is almost there. But without an entry — it is not."
                case .first: return "7 days in a row. Check Picture — there is a surprise."
                case .few: return "You can show your entry counter from Picture to friends. They will be jealous."
                case .many: return "You are a machine. Can you already see where the money goes?"
                }
            case 8:
                switch state {
                case .none: return "We keep the streak, we keep logging, we do not slow down!"
                case .first: return "Look at you! Welcome to week two!"
                case .few: return "I am starting to understand something about you... You really can control your money!"
                case .many: return "My respect. Your entries make me happy!"
                }
            case 9:
                switch state {
                case .none: return "You are almost at TEN days of logging. Keep it going!"
                case .first: return "Good job! Tomorrow you need to log all expenses too."
                case .few: return "Just a little more — and it becomes a habit."
                case .many: return "You are too good at this."
                }
            case 10:
                switch state {
                case .none: return "No entry — no congratulations."
                case .first: return "10 days. There is a new card in Picture."
                case .few: return "Day ten and we still keep the pace!"
                case .many: return "Your habit would scare anyone."
                }
            default:
                return randomizedIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
            }
        case .thai:
            switch dayNumber {
            case 2:
                switch state {
                case .none: return "เราเพิ่งเริ่มกัน แต่ถ้ายังไม่มีรายการ ก็ยังเริ่มไม่จริง บันทึกหน่อยว่าเงินวันนี้หายไปไหน"
                case .first: return "ตอนนี้เริ่มจริงแล้ว! รักษา streak ไว้และบันทึกรายจ่าย กระเป๋าเงินจะขอบคุณคุณเอง"
                case .few: return "เริ่มได้ดี! มีแววนะ... ถ้าพรุ่งนี้ไม่เทเสียก่อน สิ่งสำคัญคือความสม่ำเสมอ"
                case .many: return "ดูออกเลยว่าคุณใช้เงินเป็น ตอนนี้เหลือแค่ต้องรู้จักเก็บมัน"
                }
            case 3:
                switch state {
                case .none: return "เมื่อวานคือจุดเริ่ม วันนี้คือตอนต่อไป เพิ่มรายการแล้วรักษา streak ไว้"
                case .first: return "เราอยู่ในเกมแล้ว แวะไปดู Picture ได้เลย ตอนนี้มีอะไรให้ดูแล้ว"
                case .few: return "มากกว่าหนึ่งรายการก็คือเริ่มคุมได้แล้ว ไปต่อ"
                case .many: return "โมเมนตัมดีเลย อีกไม่นานเราจะรู้ว่าเงินรั่วไปทางไหน"
                }
            case 4:
                switch state {
                case .none: return "อย่าหยุดนะ เพิ่มรายการสักหนึ่งรายการ"
                case .first: return "มาดูกันว่าคุณจะเปลี่ยนสิ่งนี้ให้เป็นนิสัยได้ไหม"
                case .few: return "สำหรับวันที่สี่ นี่ดีมาก รักษาจังหวะไว้"
                case .many: return "รายการเยอะคือเรื่องดี แปลว่าคุณจะเริ่มเข้าใจมากขึ้น"
                }
            case 5:
                switch state {
                case .none: return "ครบรอบเล็ก ๆ แล้ว ฉลองด้วยการเพิ่มรายการดีไหม"
                case .first: return "เราอยู่ในเกมแล้ว แวะไปดู Picture มีของขวัญอยู่"
                case .few: return "เริ่มรู้สึกถึงการควบคุมแล้วใช่ไหม"
                case .many: return "นี่มันอีกระดับ ไปต่อเลย"
                }
            case 6:
                switch state {
                case .none: return "สิ่งสำคัญคือความสม่ำเสมอ! และต้องบันทึกอย่างสม่ำเสมอด้วย เพิ่มรายการสิ!"
                case .first: return "นี่คือรายจ่ายแรกของวันนี้จริง ๆ ใช่ไหม หรือว่าคุณลืมอะไรไป"
                case .few: return "บันทึกครบหรือยัง ต้องบันทึกให้หมดนะ!"
                case .many: return "ภูมิใจในตัวเองได้เลย!"
                }
            case 7:
                switch state {
                case .none: return "เกือบครบสัปดาห์แล้ว แต่ถ้าไม่มีรายการ ก็ยังไม่ใช่"
                case .first: return "7 วันติดแล้ว แวะไปดู Picture มีเซอร์ไพรส์อยู่"
                case .few: return "เอาตัวนับรายการจาก Picture ไปอวดเพื่อนได้เลย เดี๋ยวเขาอิจฉาแน่"
                case .many: return "คุณคือเครื่องจักร เริ่มเห็นหรือยังว่าเงินหายไปไหน"
                }
            case 8:
                switch state {
                case .none: return "รักษา streak ไว้ บันทึกต่อ อย่าช้า!"
                case .first: return "เก่งมาก! ยินดีต้อนรับสู่สัปดาห์ที่สอง!"
                case .few: return "ฉันเริ่มเข้าใจอะไรบางอย่างเกี่ยวกับคุณแล้ว... คุณคุมเงินตัวเองได้จริง ๆ"
                case .many: return "ขอคารวะ รายการของคุณทำให้ฉันชื่นใจ"
                }
            case 9:
                switch state {
                case .none: return "เกือบ TEN วันแล้วที่คุณบันทึกอยู่ ทำต่อไป!"
                case .first: return "เก่งมาก! พรุ่งนี้ก็ต้องบันทึกรายจ่ายทั้งหมดเหมือนกันนะ"
                case .few: return "อีกนิดเดียว — แล้วมันจะกลายเป็นนิสัย"
                case .many: return "คุณเก่งเกินไปแล้ว"
                }
            case 10:
                switch state {
                case .none: return "ไม่มีรายการ ก็ไม่มีคำยินดี"
                case .first: return "10 วันแล้ว มีการ์ดใหม่ใน Picture"
                case .few: return "วันที่สิบแล้ว เรายังรักษาจังหวะได้อยู่!"
                case .many: return "นิสัยของคุณทำให้ใคร ๆ ก็ขนลุกได้"
                }
            default:
                return randomizedIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
            }
        }
    }

    var quickGestureTutorialIgguMessage: String {
        switch language {
        case .russian:
            return "А ты знал, что есть быстрый жест для записи? Попробуй зажать и потянуть вверх кнопку ДОБАВИТЬ"
        case .english:
            return "Did you know there is a quick gesture for logging? Try pressing and pulling the ADD button upward"
        case .thai:
            return "รู้ไหมว่ามีท่าทางลัดสำหรับบันทึก ลองกดค้างแล้วลากปุ่ม ADD ขึ้นด้านบนดูสิ"
        }
    }

    var quickGestureDiscoveryHint: String {
        switch language {
        case .russian:
            return "Как круто! Интересно, может у других кнопок тоже есть быстрые жесты?"
        case .english:
            return "Nice! Makes you wonder if other buttons have quick gestures too."
        case .thai:
            return "เจ๋งมาก! หรือว่าปุ่มอื่นก็มีท่าทางลัดเหมือนกันนะ"
        }
    }

    private func igguState(todayEntriesCount: Int) -> IgguCopyState {
        switch todayEntriesCount {
        case 0: return .none
        case 1: return .first
        case 2...4: return .few
        default: return .many
        }
    }

    private func randomizedIgguMessage(state: IgguCopyState, dayNumber: Int, todayEntriesCount: Int) -> String {
        let phrases: [String]

        switch (language, state) {
        case (.russian, .none):
            phrases = [
                "Слишком близко к привычке, чтобы сдаваться!",
                "Не запишешь сегодня и все заново!",
                "Мы уже слишком далеко зашли! Запиши траты!",
                "Хорошего дня тебе! Только если сделаешь запись конечно",
                "Сегодня - точно не тот день, чтобы не делать запись!"
            ]
        case (.russian, .first):
            phrases = [
                "Все нормально, все под контролем",
                "Ты вовремя вернулся! Еще что-то тратил?",
                "Соблюдаем правила привычки! Делаем записи!",
                "Твои деньги почти победили, но ты сделал запись!",
                "Все по плану, Дни подряд не потеряны"
            ]
        case (.russian, .few):
            phrases = [
                "Повторяем за мной! Записываем каждую трату!",
                "Ритм держим! Деньги тоже держим под контролем!",
                "Закрепляем предыдущие дни!",
                "Уверенно идем! Не останавливайся",
                "Ты - непобедим! Продолжаем в том же духе"
            ]
        case (.russian, .many):
            phrases = [
                "Как нам быть со всеми этими записями?",
                "Проверь Твою Картину! Все ли карточки зеленые?",
                "Твое постоянство стоит изучить! Не все так могут!",
                "Можешь гордиться собой, у тебя точно самое большое понимание куда уходят деньги",
                "Тебе нужно не останавливаться!"
            ]
        case (.english, .none):
            phrases = [
                "You are too close to a habit to give up now!",
                "Skip today and it all resets!",
                "We have gone too far already. Log the spending!",
                "Have a good day. But only if you add an entry.",
                "Today is definitely not the day to skip logging!"
            ]
        case (.english, .first):
            phrases = [
                "All good, everything is under control.",
                "You came back in time. Spent anything else?",
                "We follow the habit rules. Keep logging!",
                "Your money almost won, but you logged an entry!",
                "Everything is on plan, streak saved."
            ]
        case (.english, .few):
            phrases = [
                "Repeat after me: log every expense!",
                "Keep the rhythm. Keep the money under control too!",
                "We lock in the previous days!",
                "Steady progress. Do not stop!",
                "You are unstoppable. Keep it going!"
            ]
        case (.english, .many):
            phrases = [
                "What do we do with all these entries?",
                "Check Picture. Are all the cards green?",
                "Your consistency deserves a study. Not everyone can do this!",
                "You should be proud. You probably understand your money flow better than anyone.",
                "Do not stop now!"
            ]
        case (.thai, .none):
            phrases = [
                "ใกล้จะเป็นนิสัยเกินกว่าจะยอมแพ้แล้ว!",
                "ถ้าวันนี้ไม่บันทึก ทุกอย่างเริ่มใหม่หมด!",
                "เรามาไกลเกินกว่าจะหยุดแล้ว! บันทึกรายจ่ายสิ!",
                "ขอให้เป็นวันที่ดีนะ แต่ต้องเพิ่มรายการก่อน",
                "วันนี้ไม่ใช่วันที่จะข้ามการบันทึกแน่ ๆ!"
            ]
        case (.thai, .first):
            phrases = [
                "ทุกอย่างโอเค ทุกอย่างยังคุมได้",
                "กลับมาทันเวลาพอดี ใช้อะไรเพิ่มอีกไหม?",
                "เราทำตามกฎของนิสัย บันทึกต่อไป!",
                "เงินของคุณเกือบชนะแล้ว แต่คุณเพิ่มรายการทัน",
                "ทุกอย่างเป็นไปตามแผน streak ยังอยู่"
            ]
        case (.thai, .few):
            phrases = [
                "พูดตามฉัน: บันทึกทุกค่าใช้จ่าย!",
                "รักษาจังหวะไว้ และคุมเงินไว้ด้วย!",
                "เรากำลังตอกย้ำวันที่ผ่านมา!",
                "ไปได้มั่นคง อย่าหยุด!",
                "คุณหยุดไม่อยู่แล้ว ไปต่อ!"
            ]
        case (.thai, .many):
            phrases = [
                "เราจะทำยังไงกับรายการเยอะขนาดนี้ดี?",
                "ลองดู Picture หน่อย การ์ดเขียวหมดหรือยัง?",
                "ความสม่ำเสมอของคุณน่าศึกษามาก ไม่ใช่ทุกคนจะทำได้!",
                "ภูมิใจได้เลย คุณเข้าใจว่าเงินหายไปไหนมากกว่าคนส่วนใหญ่แน่",
                "ห้ามหยุดตอนนี้!"
            ]
        }

        let offset: Int
        switch state {
        case .none: offset = 11
        case .first: offset = 23
        case .few: offset = 37
        case .many: offset = 53
        }

        let index = abs(dayNumber * offset + todayEntriesCount) % phrases.count
        return phrases[index]
    }

    func randomStreakCardMessage(streakCount: Int, hasTodayEntry: Bool) -> String {
        let phrases = streakCardMessages(streakCount: streakCount, hasTodayEntry: hasTodayEntry)
        return phrases.randomElement() ?? daysInRow
    }

    private func streakCardMessages(streakCount: Int, hasTodayEntry: Bool) -> [String] {
        switch language {
        case .russian:
            if streakCount == 0 {
                return ["Одна запись и мы начинаем!"]
            }

            guard hasTodayEntry else {
                return [
                    "Сегодня еще нет записи!",
                    "Не сливай счетчик!",
                    "Это твой выбор - делать запись или нет",
                    "Одна запись и деньги под контролем",
                    "Дни подряд сами себя не обновят",
                    "Подумай о расходах!"
                ]
            }

            switch streakCount {
            case 1:
                return ["Это только начало!"]
            case 2:
                return ["Сделай запись завтра!"]
            case 3:
                return ["Уже серия!"]
            case 4:
                return ["Неплохо идешь!"]
            case 5:
                return ["Держим темп!"]
            case 6:
                return ["Продолжай!"]
            case 7:
                return ["Уже неделя!"]
            case 8...11:
                return [
                    "Ты в игре!",
                    "Держим серию!",
                    "Отличная серия!"
                ]
            case 12...13:
                return [
                    "Ты в игре!",
                    "Держим серию!",
                    "Отличная серия!",
                    "Не сливай сейчас!"
                ]
            case 14...29:
                return [
                    "Уже система!",
                    "Держишь контроль!",
                    "Вот это уровень!",
                    "Уже серьезно!"
                ]
            default:
                return [
                    "Ты - машина!",
                    "Уже ничего не страшно",
                    "Тебя не остановить",
                    "Контроль - норма",
                    "Машина!"
                ]
            }
        case .english:
            if streakCount == 0 {
                return ["One entry and we begin!"]
            }

            guard hasTodayEntry else {
                return [
                    "There is still no entry today!",
                    "Do not drop the counter!",
                    "It is your choice to log today or not",
                    "One entry and money is under control",
                    "Days in a row do not update themselves",
                    "Think about your spending!"
                ]
            }

            switch streakCount {
            case 1:
                return ["It is only the beginning!"]
            case 2:
                return ["Make an entry tomorrow!"]
            case 3:
                return ["Now that is a streak!"]
            case 4:
                return ["You are doing well!"]
            case 5:
                return ["Keeping the pace!"]
            case 6:
                return ["Keep going!"]
            case 7:
                return ["Already a week!"]
            case 8...11:
                return [
                    "You are in the game!",
                    "Keep the streak going!",
                    "Great streak!"
                ]
            case 12...13:
                return [
                    "You are in the game!",
                    "Keep the streak going!",
                    "Great streak!",
                    "Do not drop it now!"
                ]
            case 14...29:
                return [
                    "Now it is a system!",
                    "You are in control!",
                    "That is a level!",
                    "This is getting serious!"
                ]
            default:
                return [
                    "You are a machine!",
                    "Nothing scares you now",
                    "You cannot be stopped",
                    "Control is the norm",
                    "Machine!"
                ]
            }
        case .thai:
            if streakCount == 0 {
                return ["แค่หนึ่งรายการ แล้วเราจะเริ่มกัน!"]
            }

            guard hasTodayEntry else {
                return [
                    "วันนี้ยังไม่มีรายการ!",
                    "อย่าทำให้ตัวนับหล่น!",
                    "จะบันทึกวันนี้หรือไม่ เป็นการตัดสินใจของคุณ",
                    "แค่หนึ่งรายการ เงินก็อยู่ในการควบคุม",
                    "วันต่อเนื่องไม่อัปเดตตัวเอง",
                    "ลองคิดถึงรายจ่ายวันนี้!"
                ]
            }

            switch streakCount {
            case 1:
                return ["นี่แค่เริ่มต้น!"]
            case 2:
                return ["พรุ่งนี้อย่าลืมบันทึก!"]
            case 3:
                return ["เป็นสตรีคแล้ว!"]
            case 4:
                return ["ไปได้ดีเลย!"]
            case 5:
                return ["รักษาจังหวะไว้!"]
            case 6:
                return ["ไปต่อ!"]
            case 7:
                return ["ครบหนึ่งสัปดาห์แล้ว!"]
            case 8...11:
                return [
                    "คุณยังอยู่ในเกม!",
                    "รักษาสตรีคไว้!",
                    "สตรีคยอดเยี่ยม!"
                ]
            case 12...13:
                return [
                    "คุณยังอยู่ในเกม!",
                    "รักษาสตรีคไว้!",
                    "สตรีคยอดเยี่ยม!",
                    "อย่าหลุดตอนนี้!"
                ]
            case 14...29:
                return [
                    "มันเริ่มเป็นระบบแล้ว!",
                    "คุณคุมอยู่!",
                    "นี่มันอีกระดับ!",
                    "จริงจังแล้วนะ!"
                ]
            default:
                return [
                    "คุณคือเครื่องจักร!",
                    "ตอนนี้ไม่มีอะไรน่ากลัวแล้ว",
                    "หยุดคุณไม่ได้",
                    "การคุมคือเรื่องปกติ",
                    "เครื่องจักร!"
                ]
            }
        }
    }

    var quickInputPrompt: String {
        switch language {
        case .russian: return "Нажми, чтобы добавить расход"
        case .english: return "Push here to add expense"
        case .thai: return "แตะเพื่อเพิ่มรายจ่าย"
        }
    }

    func randomQuickAddCTA(totalEntries: Int, hasTodayEntry: Bool) -> String {
        let phrases = quickAddCTAPhrases(totalEntries: totalEntries, hasTodayEntry: hasTodayEntry)
        return phrases.randomElement() ?? quickInputPrompt
    }

    private func quickAddCTAPhrases(totalEntries: Int, hasTodayEntry: Bool) -> [String] {
        switch language {
        case .russian:
            if totalEntries <= 5 {
                return [
                    "Нажми и запиши трату",
                    "Давай, нажми и запиши",
                    "Нажми и запиши, что ты купил"
                ]
            }

            if totalEntries <= 20 {
                var phrases = [
                    "Запиши еще",
                    "Записал — и деньги под контролем"
                ]

                if hasTodayEntry == false {
                    phrases.append("Сегодня нужно хотя бы одну")
                }

                return phrases
            }

            var phrases = [
                "Держишь контроль?",
                "Не потеряй streak 🔥"
            ]

            if hasTodayEntry == false {
                phrases.append("Сегодня нужно хотя бы одну")
            }

            return phrases
        case .english:
            if totalEntries <= 5 {
                return [
                    "Tap and log the expense",
                    "Come on, tap and log it",
                    "Tap and log what you bought"
                ]
            }

            if totalEntries <= 20 {
                var phrases = [
                    "Log one more",
                    "Logged it, money stays under control"
                ]

                if hasTodayEntry == false {
                    phrases.append("You need at least one today")
                }

                return phrases
            }

            var phrases = [
                "Still in control?",
                "Do not lose the streak 🔥"
            ]

            if hasTodayEntry == false {
                phrases.append("You need at least one today")
            }

            return phrases
        case .thai:
            if totalEntries <= 5 {
                return [
                    "แตะแล้วบันทึกรายจ่าย",
                    "มาเถอะ แตะแล้วบันทึก",
                    "แตะแล้วบันทึกว่าวันนี้ซื้ออะไร"
                ]
            }

            if totalEntries <= 20 {
                var phrases = [
                    "บันทึกเพิ่มอีก",
                    "พอบันทึกแล้ว เงินก็อยู่ในการควบคุม"
                ]

                if hasTodayEntry == false {
                    phrases.append("วันนี้ต้องมีอย่างน้อยหนึ่งรายการ")
                }

                return phrases
            }

            var phrases = [
                "ยังคุมอยู่ไหม?",
                "อย่าทำสตรีคหาย 🔥"
            ]

            if hasTodayEntry == false {
                phrases.append("วันนี้ต้องมีอย่างน้อยหนึ่งรายการ")
            }

            return phrases
        }
    }

    var tapToText: String {
        switch language {
        case .russian: return "НАЖМИ, ЧТОБЫ ДОБАВИТЬ РАСХОД"
        case .english: return "TAP TO ADD YOUR EXPENSE"
        case .thai: return "แตะเพื่อเพิ่มรายจ่าย"
        }
    }

    var firstEntryCTA: String {
        switch language {
        case .russian: return "ДОБАВЬ ПЕРВУЮ ЗАПИСЬ"
        case .english: return "ADD YOUR FIRST ENTRY"
        case .thai: return "เพิ่มรายการแรกของคุณ"
        }
    }

    var continueTodayCTA: String {
        switch language {
        case .russian: return "ПРОДОЛЖАЙ СЕГОДНЯ"
        case .english: return "KEEP GOING TODAY"
        case .thai: return "ไปต่อวันนี้"
        }
    }

    var firstEntryHint: String {
        switch language {
        case .russian: return "Начни с первой транзакции за сегодня"
        case .english: return "Start with your first transaction today"
        case .thai: return "เริ่มด้วยรายการแรกของวันนี้"
        }
    }

    var initialOnboardingMessage: String {
        switch language {
        case .russian: return "Просто записывай траты.\nНачни с одной"
        case .english: return "Just log your expenses.\nStart with one"
        case .thai: return "แค่บันทึกรายจ่าย\nเริ่มจากหนึ่งรายการ"
        }
    }

    var initialOnboardingOkay: String {
        switch language {
        case .russian: return "Ок"
        case .english: return "OK"
        case .thai: return "ตกลง"
        }
    }

    var initialHomeCTA: String {
        switch language {
        case .russian: return "Нажми сюда, чтобы добавить первый расход"
        case .english: return "Tap here to add your first expense"
        case .thai: return "แตะตรงนี้เพื่อเพิ่มรายจ่ายแรก"
        }
    }

    var initialComposerHint: String {
        switch language {
        case .russian: return "Просто введи сколько потратил и на что"
        case .english: return "Just enter how much you spent and what on"
        case .thai: return "แค่พิมพ์ว่าจ่ายไปเท่าไรและจ่ายไปกับอะไร"
        }
    }

    var streakHint: String {
        switch language {
        case .russian: return "Сегодня уже засчитано, можно просто продолжать"
        case .english: return "Today is already earned, just keep going"
        case .thai: return "วันนี้นับแล้ว เพิ่มต่อได้เลย"
        }
    }

    var keepStreakHint: String {
        switch language {
        case .russian: return "Еще одна запись поможет удержать ритм"
        case .english: return "One more entry helps keep the rhythm"
        case .thai: return "อีกหนึ่งรายการช่วยรักษาจังหวะ"
        }
    }

    var holdToSay: String {
        switch language {
        case .russian: return "ЗАЖМИ, ЧТОБЫ СКАЗАТЬ"
        case .english: return "HOLD TO SAY"
        case .thai: return "กดค้างเพื่อพูด"
        }
    }

    var voiceInput: String {
        switch language {
        case .russian: return "Голос"
        case .english: return "Voice"
        case .thai: return "เสียง"
        }
    }

    var inputFormatHint: String {
        switch language {
        case .russian: return "Формат: 150 кофе"
        case .english: return "Format: 150 coffee"
        case .thai: return "รูปแบบ: 150 กาแฟ"
        }
    }

    var quickCategories: String {
        switch language {
        case .russian: return "Быстрые категории"
        case .english: return "Quick categories"
        case .thai: return "หมวดหมู่ด่วน"
        }
    }

    var recentCategories: String {
        switch language {
        case .russian: return "Последние категории"
        case .english: return "Recent categories"
        case .thai: return "หมวดหมู่ล่าสุด"
        }
    }

    var liveParser: String {
        switch language {
        case .russian: return "Живой парсер"
        case .english: return "Live parser"
        case .thai: return "พาร์เซอร์สด"
        }
    }

    var generalCategory: String {
        switch language {
        case .russian: return "Общее"
        case .english: return "General"
        case .thai: return "ทั่วไป"
        }
    }

    var composerSave: String {
        switch language {
        case .russian: return "Сохранить запись"
        case .english: return "Save entry"
        case .thai: return "บันทึกรายการ"
        }
    }

    var previewConfirm: String {
        switch language {
        case .russian: return "Подтвердить"
        case .english: return "Confirm"
        case .thai: return "ยืนยัน"
        }
    }

    var incompleteEntryWarning: String {
        switch language {
        case .russian: return "Упс, похоже ты не ввел достаточно информации для сохранения"
        case .english: return "Oops, looks like you did not enter enough information to save"
        case .thai: return "อุ๊ปส์ ดูเหมือนว่าคุณกรอกข้อมูลไม่พอสำหรับการบันทึก"
        }
    }

    var save: String {
        switch language {
        case .russian: return "Сохранить"
        case .english: return "Save"
        case .thai: return "บันทึก"
        }
    }

    var cancel: String {
        switch language {
        case .russian: return "Отменить"
        case .english: return "Cancel"
        case .thai: return "ยกเลิก"
        }
    }

    var more: String {
        switch language {
        case .russian: return "Ещё"
        case .english: return "More"
        case .thai: return "เพิ่มเติม"
        }
    }

    var income: String {
        switch language {
        case .russian: return "Доход"
        case .english: return "Income"
        case .thai: return "รายรับ"
        }
    }

    var expense: String {
        switch language {
        case .russian: return "Расход"
        case .english: return "Expense"
        case .thai: return "รายจ่าย"
        }
    }

    var add: String {
        switch language {
        case .russian: return "Добавить"
        case .english: return "Add"
        case .thai: return "เพิ่ม"
        }
    }

    var account: String {
        switch language {
        case .russian: return "Аккаунт"
        case .english: return "Account"
        case .thai: return "บัญชี"
        }
    }

    var analyze: String {
        switch language {
        case .russian: return "Анализ"
        case .english: return "Analyze"
        case .thai: return "วิเคราะห์"
        }
    }

    var holdAndDrag: String {
        switch language {
        case .russian: return "зажми + веди"
        case .english: return "hold + drag"
        case .thai: return "กดค้าง + ลาก"
        }
    }

    var history: String {
        switch language {
        case .russian: return "История"
        case .english: return "History"
        case .thai: return "ประวัติ"
        }
    }

    var historyCoachIntroMessage: String {
        switch language {
        case .russian: return "Здесь все твои траты\nТы начнешь видеть, куда уходят деньги"
        case .english: return "This is where the money really goes"
        case .thai: return "นี่แหละคือที่ที่เงินหายไปจริง ๆ"
        }
    }

    var historyCoachPicturePromptMessage: String {
        switch language {
        case .russian: return "Переключись сюда\nТут ты видишь КАРТИНУ целиком"
        case .english: return "Switch here\nHere you see the whole PICTURE"
        case .thai: return "สลับมาที่นี่\nตรงนี้คุณจะเห็นภาพทั้งหมด"
        }
    }

    var historyCoachPictureIntroMessage: String {
        switch language {
        case .russian: return "Здесь всё главное\nЧем больше записываешь — тем больше понимаешь"
        case .english: return "Everything important is here\nThe more you log, the more you understand"
        case .thai: return "ทุกอย่างสำคัญอยู่ที่นี่\nยิ่งคุณบันทึกมาก คุณก็ยิ่งเข้าใจมากขึ้น"
        }
    }

    var overview: String {
        switch language {
        case .russian: return "Обзор"
        case .english: return "Overview"
        case .thai: return "ภาพรวม"
        }
    }

    var professionalAnalysis: String {
        switch language {
        case .russian: return "Картина"
        case .english: return "Big Picture"
        case .thai: return "ภาพใหญ่"
        }
    }

    var proAnalysis: String {
        switch language {
        case .russian: return "Анализ"
        case .english: return "Analysis"
        case .thai: return "วิเคราะห์"
        }
    }

    var proCashFlowTitle: String {
        switch language {
        case .russian: return "Кэш-флоу"
        case .english: return "Cash Flow"
        case .thai: return "กระแสเงินสด"
        }
    }

    var proCashFlowSubtitle: String {
        switch language {
        case .russian: return "Ты в плюсе или нет вообще"
        case .english: return "Are you in the black overall"
        case .thai: return "ภาพรวมยังบวกอยู่ไหม"
        }
    }

    var proCategoriesTitle: String {
        switch language {
        case .russian: return "Categories"
        case .english: return "Categories"
        case .thai: return "Categories"
        }
    }

    var proCategoriesSubtitle: String {
        switch language {
        case .russian: return "Вот где ты теряешь деньги"
        case .english: return "Here is where money slips away"
        case .thai: return "เงินกำลังไหลออกตรงนี้"
        }
    }

    var proTimelineTitle: String {
        switch language {
        case .russian: return "Timeline"
        case .english: return "Timeline"
        case .thai: return "Timeline"
        }
    }

    var proTimelineSubtitle: String {
        switch language {
        case .russian: return "В какие дни ты сливаешь больше всего"
        case .english: return "Which days burn the most money"
        case .thai: return "วันไหนที่ไหลแรงที่สุด"
        }
    }

    var proComparisonTitle: String {
        switch language {
        case .russian: return "Comparison"
        case .english: return "Comparison"
        case .thai: return "Comparison"
        }
    }

    var proComparisonSubtitle: String {
        switch language {
        case .russian: return "Ты стал хуже или лучше"
        case .english: return "Are you getting worse or better"
        case .thai: return "ช่วงนี้ดีขึ้นหรือแย่ลง"
        }
    }

    var proBehaviorTitle: String {
        switch language {
        case .russian: return "Behavior"
        case .english: return "Behavior"
        case .thai: return "Behavior"
        }
    }

    var proBehaviorSubtitle: String {
        switch language {
        case .russian: return "Контроль или просто хаос"
        case .english: return "Control or just chaos"
        case .thai: return "คุมอยู่หรือยังมั่วอยู่"
        }
    }

    var proTrendTitle: String {
        switch language {
        case .russian: return "7 дней / net"
        case .english: return "7 days / net"
        case .thai: return "7 วัน / net"
        }
    }

    var proCurrentPeriodTitle: String {
        switch language {
        case .russian: return "Сейчас"
        case .english: return "Current"
        case .thai: return "ตอนนี้"
        }
    }

    var proPreviousPeriodTitle: String {
        switch language {
        case .russian: return "До этого"
        case .english: return "Previous"
        case .thai: return "ก่อนหน้า"
        }
    }

    var proTransactionsTitle: String {
        switch language {
        case .russian: return "Транзакции"
        case .english: return "Transactions"
        case .thai: return "รายการ"
        }
    }

    var proActiveDaysTitle: String {
        switch language {
        case .russian: return "Активные дни"
        case .english: return "Active days"
        case .thai: return "วันที่แอคทีฟ"
        }
    }

    var proFrequencyTitle: String {
        switch language {
        case .russian: return "Частота"
        case .english: return "Frequency"
        case .thai: return "ความถี่"
        }
    }

    var proControlTitle: String {
        switch language {
        case .russian: return "Состояние"
        case .english: return "State"
        case .thai: return "สถานะ"
        }
    }

    var management: String {
        switch language {
        case .russian: return "Управление"
        case .english: return "Manage"
        case .thai: return "จัดการ"
        }
    }

    var analytics: String {
        switch language {
        case .russian: return "Аналитика"
        case .english: return "Analytics"
        case .thai: return "วิเคราะห์"
        }
    }

    var cashFlow: String {
        switch language {
        case .russian: return "Деньги"
        case .english: return "Cash Flow"
        case .thai: return "เงินเข้าออก"
        }
    }

    var categories: String {
        switch language {
        case .russian: return "Категории"
        case .english: return "Categories"
        case .thai: return "หมวดหมู่"
        }
    }

    var charts: String {
        switch language {
        case .russian: return "Графики"
        case .english: return "Charts"
        case .thai: return "กราฟ"
        }
    }

    var character: String {
        switch language {
        case .russian: return "Персонаж"
        case .english: return "Character"
        case .thai: return "ตัวละคร"
        }
    }

    var settings: String {
        switch language {
        case .russian: return "Настройки"
        case .english: return "Settings"
        case .thai: return "ตั้งค่า"
        }
    }

    var wallets: String {
        switch language {
        case .russian: return "Кошельки"
        case .english: return "Wallets"
        case .thai: return "กระเป๋า"
        }
    }

    var budgets: String {
        switch language {
        case .russian: return "Бюджеты"
        case .english: return "Budgets"
        case .thai: return "งบประมาณ"
        }
    }

    var balance: String {
        switch language {
        case .russian: return "Баланс"
        case .english: return "Balance"
        case .thai: return "ยอดรวม"
        }
    }

    var accounts: String {
        switch language {
        case .russian: return "Счета"
        case .english: return "Accounts"
        case .thai: return "บัญชีเงิน"
        }
    }

    var addAccount: String {
        switch language {
        case .russian: return "Добавить"
        case .english: return "Add"
        case .thai: return "เพิ่ม"
        }
    }

    var languageSection: String {
        switch language {
        case .russian: return "Язык"
        case .english: return "Language"
        case .thai: return "ภาษา"
        }
    }

    var languageSettingsTitle: String {
        switch language {
        case .russian: return "Язык (Language)"
        case .english: return "Language (Язык)"
        case .thai: return "ภาษา (Language)"
        }
    }

    var accountSection: String {
        switch language {
        case .russian: return "Аккаунт"
        case .english: return "Account"
        case .thai: return "บัญชี"
        }
    }

    var streakStyleSection: String {
        switch language {
        case .russian: return "Стиль streak"
        case .english: return "Streak style"
        case .thai: return "รูปแบบสตรีค"
        }
    }

    var adminSection: String {
        switch language {
        case .russian: return "Временно"
        case .english: return "Temporary"
        case .thai: return "ชั่วคราว"
        }
    }

    var adminMode: String {
        switch language {
        case .russian: return "Открыть все карточки"
        case .english: return "Open all cards"
        case .thai: return "เปิดการ์ดทั้งหมด"
        }
    }

    var adminModeHint: String {
        switch language {
        case .russian: return "Временно открывает все карточки в Картине"
        case .english: return "Temporarily unlocks every card in Big Picture"
        case .thai: return "ปลดล็อกการ์ดทั้งหมดใน Big Picture ชั่วคราว"
        }
    }

    var mockData: String {
        switch language {
        case .russian: return "Mock-up data"
        case .english: return "Mock-up data"
        case .thai: return "Mock-up data"
        }
    }

    var mockDataHint: String {
        switch language {
        case .russian: return "Вкл: демо-данные. Выкл: пустое приложение как при первом запуске"
        case .english: return "On: demo data. Off: empty app like a first launch"
        case .thai: return "เปิด: ข้อมูลเดโม ปิด: แอปว่างเหมือนเปิดครั้งแรก"
        }
    }

    var appleAccount: String {
        switch language {
        case .russian: return "Apple Account"
        case .english: return "Apple Account"
        case .thai: return "Apple Account"
        }
    }

    var signInSoon: String {
        switch language {
        case .russian: return "Скоро вход"
        case .english: return "Sign in soon"
        case .thai: return "เร็ว ๆ นี้"
        }
    }

    var currency: String {
        switch language {
        case .russian: return "Валюта"
        case .english: return "Currency"
        case .thai: return "สกุลเงิน"
        }
    }

    var mainCurrency: String {
        switch language {
        case .russian: return "Главная валюта"
        case .english: return "Main currency"
        case .thai: return "สกุลเงินหลัก"
        }
    }

    var activeCurrencies: String {
        switch language {
        case .russian: return "Активные валюты"
        case .english: return "Active currencies"
        case .thai: return "สกุลเงินที่ใช้งาน"
        }
    }

    var activeCurrenciesHint: String {
        switch language {
        case .russian: return "Эти валюты будут доступны во время ввода"
        case .english: return "These currencies will be available while entering transactions"
        case .thai: return "สกุลเงินเหล่านี้จะแสดงตอนบันทึกรายการ"
        }
    }

    var activeCurrenciesLimitHint: String {
        switch language {
        case .russian: return "Можно выбрать не больше 3 валют"
        case .english: return "Choose up to 3 currencies"
        case .thai: return "เลือกได้สูงสุด 3 สกุลเงิน"
        }
    }

    var reminders: String {
        switch language {
        case .russian: return "Напоминания"
        case .english: return "Reminders"
        case .thai: return "การแจ้งเตือน"
        }
    }

    var exchangeRateCreditsTitle: String {
        switch language {
        case .russian: return "Курсы валют"
        case .english: return "Exchange rates"
        case .thai: return "อัตราแลกเปลี่ยน"
        }
    }

    var exchangeRateCreditsBody: String {
        switch language {
        case .russian: return "Фиатные курсы в приложении предоставляет ExchangeRate-API, а курс USDT дополняется через Coinbase. Все значения используются как справочные."
        case .english: return "Fiat exchange rates in the app are provided by ExchangeRate-API, and USDT rates are supplemented via Coinbase. All values are for informational use."
        case .thai: return "อัตรา fiat ในแอปมาจาก ExchangeRate-API และอัตรา USDT เสริมผ่าน Coinbase โดยใช้เพื่อการอ้างอิง"
        }
    }

    var exchangeRateCreditsLinkLabel: String {
        switch language {
        case .russian: return "Rates By Exchange Rate API"
        case .english: return "Rates By Exchange Rate API"
        case .thai: return "Rates By Exchange Rate API"
        }
    }

    var exchangeRateCreditsTermsLabel: String {
        switch language {
        case .russian: return "Условия использования"
        case .english: return "Terms of use"
        case .thai: return "ข้อกำหนดการใช้งาน"
        }
    }

    var coinbaseCreditsLinkLabel: String {
        switch language {
        case .russian: return "Coinbase Data API"
        case .english: return "Coinbase Data API"
        case .thai: return "Coinbase Data API"
        }
    }

    var timezone: String {
        switch language {
        case .russian: return "Часовой пояс"
        case .english: return "Timezone"
        case .thai: return "เขตเวลา"
        }
    }

    var onboardingSection: String {
        switch language {
        case .russian: return "Обучение"
        case .english: return "Onboarding"
        case .thai: return "การสอนใช้งาน"
        }
    }

    var replayOnboarding: String {
        switch language {
        case .russian: return "Пройти обучение заново"
        case .english: return "Replay onboarding"
        case .thai: return "เริ่มการสอนใหม่"
        }
    }

    var replayOnboardingHint: String {
        switch language {
        case .russian: return "Сбрасывает флаг обучения, чтобы снова показать обучающие подсказки"
        case .english: return "Clears onboarding progress so tutorial hints can be shown again"
        case .thai: return "ล้างสถานะการสอนเพื่อให้แสดงคำแนะนำทั้งหมดอีกครั้ง"
        }
    }

    var igguLabel: String {
        switch language {
        case .russian: return "Иггу"
        case .english: return "Iggu"
        case .thai: return "อิกกู"
        }
    }

    var addCategory: String {
        switch language {
        case .russian: return "Добавить категорию"
        case .english: return "Add category"
        case .thai: return "เพิ่มหมวดหมู่"
        }
    }

    var editCategory: String {
        switch language {
        case .russian: return "Изменить категорию"
        case .english: return "Edit category"
        case .thai: return "แก้ไขหมวดหมู่"
        }
    }

    var categoryName: String {
        switch language {
        case .russian: return "Название"
        case .english: return "Name"
        case .thai: return "ชื่อ"
        }
    }

    var categoryIcon: String {
        switch language {
        case .russian: return "Иконка"
        case .english: return "Icon"
        case .thai: return "ไอคอน"
        }
    }

    var categoryColor: String {
        switch language {
        case .russian: return "Цвет"
        case .english: return "Color"
        case .thai: return "สี"
        }
    }

    var saveCategory: String {
        switch language {
        case .russian: return "Сохранить категорию"
        case .english: return "Save category"
        case .thai: return "บันทึกหมวดหมู่"
        }
    }

    var selectTimezone: String {
        switch language {
        case .russian: return "Выбрать часовой пояс"
        case .english: return "Choose timezone"
        case .thai: return "เลือกเขตเวลา"
        }
    }

    var on: String {
        switch language {
        case .russian: return "Вкл"
        case .english: return "On"
        case .thai: return "เปิด"
        }
    }

    var off: String {
        switch language {
        case .russian: return "Выкл"
        case .english: return "Off"
        case .thai: return "ปิด"
        }
    }

    var transaction: String {
        switch language {
        case .russian: return "Транзакция"
        case .english: return "Transaction"
        case .thai: return "รายการ"
        }
    }

    var overviewPlaceholder: String {
        switch language {
        case .russian: return "Короткая сводка по деньгам появится здесь."
        case .english: return "A quick money summary will appear here."
        case .thai: return "สรุปเงินแบบสั้นจะแสดงที่นี่"
        }
    }

    var cashFlowPlaceholder: String {
        switch language {
        case .russian: return "Движение денег по дням и неделям добавим следующим шагом."
        case .english: return "Daily and weekly cash flow will come next."
        case .thai: return "กระแสเงินรายวันและรายสัปดาห์จะเพิ่มในขั้นต่อไป"
        }
    }

    var categoriesPlaceholder: String {
        switch language {
        case .russian: return "Разбивка расходов и доходов по категориям будет здесь."
        case .english: return "Expense and income categories will live here."
        case .thai: return "หมวดหมู่รายรับและรายจ่ายจะแสดงที่นี่"
        }
    }

    func localizedCategoryName(_ rawName: String) -> String {
        switch rawName.lowercased() {
        case "food", "еда", "อาหาร":
            switch language {
            case .russian: return "Еда"
            case .english: return "Food"
            case .thai: return "อาหาร"
            }
        case "transport", "транспорт", "การเดินทาง":
            switch language {
            case .russian: return "Транспорт"
            case .english: return "Transport"
            case .thai: return "การเดินทาง"
            }
        case "salary", "зарплата", "เงินเดือน":
            switch language {
            case .russian: return "Зарплата"
            case .english: return "Salary"
            case .thai: return "เงินเดือน"
            }
        case "subscriptions", "подписки", "การสมัครสมาชิก":
            switch language {
            case .russian: return "Подписки"
            case .english: return "Subscriptions"
            case .thai: return "การสมัครสมาชิก"
            }
        case "shopping", "покупки", "ช้อปปิ้ง":
            switch language {
            case .russian: return "Покупки"
            case .english: return "Shopping"
            case .thai: return "ช้อปปิ้ง"
            }
        case "coffee", "кофе", "กาแฟ":
            switch language {
            case .russian: return "Кофе"
            case .english: return "Coffee"
            case .thai: return "กาแฟ"
            }
        case "housing", "home", "жилье", "ที่อยู่อาศัย":
            switch language {
            case .russian: return "Жилье"
            case .english: return "Housing"
            case .thai: return "ที่อยู่อาศัย"
            }
        case "utilities", "коммуналка", "ค่าสาธารณูปโภค":
            switch language {
            case .russian: return "Коммуналка"
            case .english: return "Utilities"
            case .thai: return "ค่าสาธารณูปโภค"
            }
        case "health", "здоровье", "สุขภาพ":
            switch language {
            case .russian: return "Здоровье"
            case .english: return "Health"
            case .thai: return "สุขภาพ"
            }
        case "entertainment", "развлечения", "ความบันเทิง":
            switch language {
            case .russian: return "Развлечения"
            case .english: return "Entertainment"
            case .thai: return "ความบันเทิง"
            }
        case "education", "обучение", "การศึกษา":
            switch language {
            case .russian: return "Обучение"
            case .english: return "Education"
            case .thai: return "การศึกษา"
            }
        case "freelance", "фриланс", "ฟรีแลนซ์":
            switch language {
            case .russian: return "Фриланс"
            case .english: return "Freelance"
            case .thai: return "ฟรีแลนซ์"
            }
        case "gift", "gifts", "подарки", "ของขวัญ":
            switch language {
            case .russian: return "Подарки"
            case .english: return "Gift"
            case .thai: return "ของขวัญ"
            }
        case "other", "general", "другое", "อื่นๆ":
            switch language {
            case .russian: return "Другое"
            case .english: return "Other"
            case .thai: return "อื่นๆ"
            }
        default:
            return rawName
        }
    }

    var chartsPlaceholder: String {
        switch language {
        case .russian: return "Графики оставляем в MVP-рамках как подготовленный экран."
        case .english: return "Charts stay as a prepared MVP screen for now."
        case .thai: return "กราฟจะเป็นหน้าที่เตรียมไว้สำหรับ MVP ตอนนี้"
        }
    }

    var characterPlaceholder: String {
        switch language {
        case .russian: return "Место для финансового персонажа и его подсказок."
        case .english: return "A home for the finance character and its tips."
        case .thai: return "พื้นที่สำหรับตัวละครการเงินและคำแนะนำ"
        }
    }

    var currentCashFlow: String {
        switch language {
        case .russian: return "Итого"
        case .english: return "Total"
        case .thai: return "รวม"
        }
    }

    var currentPeriod: String {
        switch language {
        case .russian: return "За этот месяц"
        case .english: return "This month"
        case .thai: return "เดือนนี้"
        }
    }

    var yourStreak: String {
        switch language {
        case .russian: return "Твой streak"
        case .english: return "Your streak"
        case .thai: return "สตรีคของคุณ"
        }
    }

    var keepYourStreak: String {
        switch language {
        case .russian: return "ДЕРЖИ СЕРИЮ"
        case .english: return "KEEP STREAK"
        case .thai: return "รักษาสตรีค"
        }
    }

    var streakMotivation: String {
        switch language {
        case .russian: return "контроль над деньгами"
        case .english: return "stay in control"
        case .thai: return "คุมเงินให้อยู่มือ"
        }
    }

    func streakRewardHint(_ remaining: Int) -> String {
        switch language {
        case .russian:
            return remaining > 0 ? "Еще \(remaining) до бонуса" : "Бонус открыт"
        case .english:
            return remaining > 0 ? "\(remaining) more for bonus" : "Bonus unlocked"
        case .thai:
            return remaining > 0 ? "อีก \(remaining) เพื่อโบนัส" : "ปลดล็อกโบนัสแล้ว"
        }
    }

    func entriesToday(_ count: Int, goal: Int) -> String {
        switch language {
        case .russian:
            switch count {
            case 1: return "Начал 👍"
            case 2: return "Уже лучше"
            case 3: return "Хороший контроль 🔥"
            case 4: return "Чистая работа"
            case 5...: return "Траты боятся тебя!"
            default: return "Еще без записей"
            }
        case .english:
            switch count {
            case 1: return "Started 👍"
            case 2: return "Already better"
            case 3: return "Good control 🔥"
            case 4: return "Clean work"
            case 5...: return "Expenses are afraid of you!"
            default: return "No entries yet"
            }
        case .thai:
            switch count {
            case 1: return "เริ่มแล้ว 👍"
            case 2: return "ดีขึ้นแล้ว"
            case 3: return "คุมได้ดี 🔥"
            case 4: return "งานเนี๊ยบ"
            case 5...: return "รายจ่ายกลัวคุณ!"
            default: return "ยังไม่มีรายการ"
            }
        }
    }

    func entriesRemaining(_ remaining: Int) -> String {
        switch language {
        case .russian: return remaining > 0 ? "Еще \(remaining) до комплимента" : "Комплимент готов"
        case .english: return remaining > 0 ? "\(remaining) more for compliment" : "Compliment ready"
        case .thai: return remaining > 0 ? "อีก \(remaining) เพื่อรับคำชม" : "คำชมพร้อมแล้ว"
        }
    }

    var composerPlaceholderExamples: [String] {
        switch language {
        case .russian:
            return [
                "150 кофе",
                "4590 бензин",
                "399 подписка",
                "150000 зарплата"
            ]
        case .english:
            return [
                "150 coffee",
                "4590 gas",
                "399 netflix",
                "150000 salary"
            ]
        case .thai:
            return [
                "150 กาแฟ",
                "4590 น้ำมัน",
                "399 เน็ตฟลิกซ์",
                "150000 เงินเดือน"
            ]
        }
    }

    func weekdayShort(_ weekday: Int) -> String {
        switch language {
        case .russian:
            return ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"][max(min(weekday - 2, 6), 0)]
        case .english:
            return ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][max(min(weekday - 2, 6), 0)]
        case .thai:
            return ["จ", "อ", "พ", "พฤ", "ศ", "ส", "อา"][max(min(weekday - 2, 6), 0)]
        }
    }

    func homeInsight(_ rawValue: String) -> String {
        switch rawValue {
        case "Streak on track":
            switch language {
            case .russian: return "Серия держится"
            case .english: return "Streak on track"
            case .thai: return "สตรีคยังดีอยู่"
            }
        case "Type amount first":
            return typeAmountFirstMessage
        case "Expense captured":
            switch language {
            case .russian: return "Расход записан"
            case .english: return "Expense captured"
            case .thai: return "บันทึกรายจ่ายแล้ว"
            }
        case "Income logged":
            switch language {
            case .russian: return "Доход записан"
            case .english: return "Income logged"
            case .thai: return "บันทึกรายรับแล้ว"
            }
        case "Записано":
            switch language {
            case .russian: return "Записано"
            case .english: return "Saved"
            case .thai: return "บันทึกแล้ว"
            }
        case "Норм 👍":
            switch language {
            case .russian: return "Норм 👍"
            case .english: return "Nice 👍"
            case .thai: return "โอเค 👍"
            }
        case "Хороший контроль 🔥":
            return homeFeedbackMessage(todayCount: 2, earnedToday: false, streakCount: 0)
        case "Ты начинаешь управлять 💪":
            return homeFeedbackMessage(todayCount: 4, earnedToday: false, streakCount: 0)
        case "Полный контроль 💎":
            return homeFeedbackMessage(todayCount: 5, earnedToday: false, streakCount: 0)
        case "Ты держишься 💪":
            return homeFeedbackMessage(todayCount: 1, earnedToday: true, streakCount: 2)
        default:
            return rawValue
        }
    }

    func transactionKind(_ kind: QuickTransactionKind) -> String {
        switch kind {
        case .expense: return expense
        case .income: return income
        }
    }

    func daySummary(expense expenseAmount: String, income incomeAmount: String) -> String {
        "\(expense) \(expenseAmount) • \(income) \(incomeAmount)"
    }

    var localeIdentifier: String {
        switch language {
        case .russian: return "ru_RU"
        case .english: return "en_US"
        case .thai: return "th_TH"
        }
    }

    var historyEmptyTitle: String {
        switch language {
        case .russian: return "Сейчас тут ничего нет"
        case .english: return "Nothing here yet"
        case .thai: return "ตอนนี้ยังไม่มีอะไรตรงนี้"
        }
    }

    var historyEmptySubtitle: String {
        switch language {
        case .russian: return "Записывайте свои траты и доходы и смотрите историю движения денег тут!"
        case .english: return "Log your spending and income, and your money history will show up here."
        case .thai: return "บันทึกรายรับรายจ่ายของคุณ แล้วประวัติการเคลื่อนไหวของเงินจะมาแสดงที่นี่"
        }
    }

    var editAction: String {
        switch language {
        case .russian: return "Изменить"
        case .english: return "Edit"
        case .thai: return "แก้ไข"
        }
    }

    var deleteAction: String {
        switch language {
        case .russian: return "Удалить"
        case .english: return "Delete"
        case .thai: return "ลบ"
        }
    }

    var undoAction: String {
        switch language {
        case .russian: return "Отменить"
        case .english: return "Undo"
        case .thai: return "เลิกทำ"
        }
    }

    func undoDeletionSubtitle(_ title: String) -> String {
        switch language {
        case .russian: return "\"\(title)\" можно вернуть"
        case .english: return "\"\(title)\" can be restored"
        case .thai: return "กู้คืน \"\(title)\" ได้"
        }
    }

    func fallbackTransactionTitle(for type: TransactionType) -> String {
        switch type {
        case .income:
            return income
        case .expense:
            return transaction
        }
    }

    var editTransactionTitle: String {
        switch language {
        case .russian: return "Редактировать"
        case .english: return "Edit Transaction"
        case .thai: return "แก้ไขรายการ"
        }
    }

    var amountPlaceholder: String {
        switch language {
        case .russian: return "Сумма"
        case .english: return "Amount"
        case .thai: return "จำนวนเงิน"
        }
    }

    var notePlaceholder: String {
        switch language {
        case .russian: return "Заметка"
        case .english: return "Note"
        case .thai: return "โน้ต"
        }
    }

    var categoryTitle: String {
        switch language {
        case .russian: return "Категория"
        case .english: return "Category"
        case .thai: return "หมวดหมู่"
        }
    }

    var typeAmountFirstMessage: String {
        switch language {
        case .russian: return "Сначала введи сумму"
        case .english: return "Type amount first"
        case .thai: return "ใส่จำนวนเงินก่อน"
        }
    }

    func homeFeedbackMessage(todayCount: Int, earnedToday: Bool, streakCount: Int) -> String {
        switch todayCount {
        case 1:
            if earnedToday && streakCount > 1 {
                switch language {
                case .russian: return "Ты держишься 💪"
                case .english: return "You are holding up 💪"
                case .thai: return "คุณยังไหวอยู่ 💪"
                }
            }

            switch language {
            case .russian: return "Норм 👍"
            case .english: return "Nice 👍"
            case .thai: return "โอเค 👍"
            }
        case 2...3:
            switch language {
            case .russian: return "Хороший контроль 🔥"
            case .english: return "Good control 🔥"
            case .thai: return "คุมดีมาก 🔥"
            }
        case 4:
            switch language {
            case .russian: return "Ты начинаешь управлять 💪"
            case .english: return "You are taking control 💪"
            case .thai: return "คุณเริ่มคุมได้แล้ว 💪"
            }
        default:
            switch language {
            case .russian: return "Полный контроль 💎"
            case .english: return "Full control 💎"
            case .thai: return "คุมเต็มที่ 💎"
            }
        }
    }

    func notificationTitle(_ kind: AppNotificationKind) -> String {
        switch (kind, language) {
        case (.dailySave, .russian): return "Сохрани streak"
        case (.dailySave, .english): return "Save your streak"
        case (.dailySave, .thai): return "รักษา streak"
        case (.latePressure, .russian): return "Ещё не поздно"
        case (.latePressure, .english): return "Still time today"
        case (.latePressure, .thai): return "วันนี้ยังทัน"
        case (.winProgress, .russian): return "Это засчитано"
        case (.winProgress, .english): return "That counts"
        case (.winProgress, .thai): return "นับแล้ว"
        }
    }

    func notificationBody(_ kind: AppNotificationKind, seed: Int) -> String {
        let options: [String]

        switch (kind, language) {
        case (.dailySave, .russian):
            options = [
                "1 запись — и streak жив",
                "Запиши одну трату и закрой день",
                "Сегодня хватит одной записи",
                "Ты ещё не отметил сегодня",
                "Зайди на 5 секунд и запиши",
                "Одна запись = день засчитан",
                "Начни с одной траты",
                "Сделай запись и будь свободен",
                "Просто отметь один расход",
                "Давай быстро закроем сегодня"
            ]
        case (.dailySave, .english):
            options = [
                "One entry keeps the streak alive",
                "Log one expense and close the day",
                "One entry is enough today",
                "You still have not checked in today",
                "Jump in for 5 seconds and log it",
                "One entry and the day counts",
                "Start with one expense",
                "Make one entry and be done",
                "Just mark one expense",
                "Let us close today quickly"
            ]
        case (.dailySave, .thai):
            options = [
                "หนึ่งรายการก็พอให้ streak อยู่ต่อ",
                "บันทึกรายจ่ายเดียวแล้วปิดวันได้เลย",
                "วันนี้ขอแค่หนึ่งรายการพอ",
                "วันนี้คุณยังไม่ได้เช็กอิน",
                "แวะมา 5 วินาทีแล้วบันทึกไว้",
                "หนึ่งรายการ = วันนี้นับ",
                "เริ่มจากรายจ่ายเดียวก่อน",
                "บันทึกหนึ่งครั้งแล้วจบได้เลย",
                "แค่จดรายจ่ายหนึ่งรายการ",
                "ปิดวันนี้แบบไว ๆ กัน"
            ]
        case (.latePressure, .russian):
            options = [
                "Сегодня ещё можно спасти streak",
                "Не теряй день просто так",
                "Осталась одна запись до серии",
                "Ты правда сейчас сдашься?",
                "Серия почти сломана",
                "Один шаг — и день твой",
                "Не дай streak умереть сегодня",
                "Ты был так близко",
                "Сейчас или ноль",
                "Ещё 5 секунд — и ты сохранил всё"
            ]
        case (.latePressure, .english):
            options = [
                "You can still save the streak today",
                "Do not lose the day for nothing",
                "One more entry keeps the run alive",
                "Are you really giving up now?",
                "The streak is close to breaking",
                "One step and the day is yours",
                "Do not let the streak die tonight",
                "You were this close",
                "Now or zero",
                "Five more seconds and you save it"
            ]
        case (.latePressure, .thai):
            options = [
                "วันนี้ยังพอช่วย streak ได้",
                "อย่าปล่อยวันนี้หายไปฟรี ๆ",
                "เหลืออีกหนึ่งรายการเพื่อรักษาซีรีส์",
                "จะยอมแพ้ตอนนี้จริงเหรอ",
                "streak เกือบขาดแล้ว",
                "อีกก้าวเดียววันนี้ก็เป็นของคุณ",
                "อย่าปล่อยให้ streak ตายคืนนี้",
                "คุณเกือบทำได้แล้ว",
                "ตอนนี้หรือศูนย์",
                "อีก 5 วินาทีคุณก็รักษามันไว้ได้"
            ]
        case (.winProgress, _):
            options = []
        }

        guard options.isEmpty == false else { return "" }
        return options[abs(seed) % options.count]
    }

    func winProgressBody(_ event: AppNotificationWinEvent) -> String {
        switch (event, language) {
        case let (.streak(days), .russian):
            switch days {
            case 3: return "3 дня подряд. Уже не случайность"
            case 7: return "7 дней. Ты реально начал держать контроль"
            case 14: return "14 дней. Это уже похоже на систему"
            case 30: return "30 дней. Это уже режим"
            default: return "\(days) дней подряд. Это считается"
            }
        case let (.streak(days), .english):
            switch days {
            case 3: return "3 days in a row. Not random anymore"
            case 7: return "7 days. You are actually building control"
            case 14: return "14 days. This is starting to look like a system"
            case 30: return "30 days. This is a real routine now"
            default: return "\(days) days in a row. That counts"
            }
        case let (.streak(days), .thai):
            switch days {
            case 3: return "3 วันติดแล้ว นี่ไม่ใช่เรื่องบังเอิญ"
            case 7: return "7 วันแล้ว คุณเริ่มคุมได้จริง ๆ"
            case 14: return "14 วันแล้ว นี่เริ่มเป็นระบบแล้ว"
            case 30: return "30 วันแล้ว นี่คือวินัยจริง ๆ"
            default: return "\(days) วันติดแล้ว แบบนี้นับจริง"
            }
        case (.threeEntriesToday, .russian):
            return "Сегодня был сильный день"
        case (.threeEntriesToday, .english):
            return "Strong day today"
        case (.threeEntriesToday, .thai):
            return "วันนี้เป็นวันที่แข็งแรงมาก"
        case (.threeActiveDaysInSeven, .russian):
            return "Это уже похоже на систему"
        case (.threeActiveDaysInSeven, .english):
            return "This is starting to look like a system"
        case (.threeActiveDaysInSeven, .thai):
            return "นี่เริ่มดูเป็นระบบแล้ว"
        }
    }
}

extension AppCopy {
    var yourBigPicture: String {
        switch language {
        case .russian: return "Твоя Картина"
        case .english: return "Your Big Picture"
        case .thai: return "ภาพใหญ่ของคุณ"
        }
    }

    var bigPictureLoadingText: String {
        switch language {
        case .russian: return "Секунду, собираю Твою Картину"
        case .english: return "One second, assembling Your Big Picture"
        case .thai: return "เดี๋ยวนะ กำลังประกอบภาพใหญ่ของคุณ"
        }
    }

    var customizeWidgetsTitle: String {
        switch language {
        case .russian: return "Редактировать"
        case .english: return "Edit"
        case .thai: return "แก้ไข"
        }
    }

    var bigPictureEditHint: String {
        switch language {
        case .russian: return "Зажми и перетаскивай. Кнопка в углу меняет размер."
        case .english: return "Long press to move. Corner button changes size."
        case .thai: return "กดค้างเพื่อย้าย ปุ่มมุมขวาไว้เปลี่ยนขนาด"
        }
    }

    var doneTitle: String {
        switch language {
        case .russian: return "Готово"
        case .english: return "Done"
        case .thai: return "เสร็จ"
        }
    }

    var characterPulseTitle: String {
        switch language {
        case .russian: return "Оценка Иггу"
        case .english: return "Iggu Rating"
        case .thai: return "คะแนนของอิกกู"
        }
    }

    var igguRatingIntroText: String {
        switch language {
        case .russian: return "Делай записи каждый день, чтобы понять куда уходят твои деньги"
        case .english: return "Log every day to understand where your money is going"
        case .thai: return "จดบันทึกทุกวันเพื่อให้เข้าใจว่าเงินของคุณหายไปไหน"
        }
    }

    var disciplineTitle: String {
        switch language {
        case .russian: return "Дисциплина"
        case .english: return "Discipline"
        case .thai: return "วินัย"
        }
    }

    var spendTodayTitle: String {
        switch language {
        case .russian: return "Сегодня потратил"
        case .english: return "Spent Today"
        case .thai: return "ใช้วันนี้"
        }
    }

    var topCategoriesPulseTitle: String {
        switch language {
        case .russian: return "Топ категория"
        case .english: return "Top Category"
        case .thai: return "หมวดหลัก"
        }
    }

    var patternDayTitle: String {
        switch language {
        case .russian: return "Паттерн дня"
        case .english: return "Pattern"
        case .thai: return "แพตเทิร์น"
        }
    }

    var comparisonTitle: String {
        switch language {
        case .russian: return "Сравнение"
        case .english: return "Comparison"
        case .thai: return "เทียบเมื่อวาน"
        }
    }

    var activityTitle: String {
        switch language {
        case .russian: return "Записи сегодня"
        case .english: return "Entries Today"
        case .thai: return "รายการวันนี้"
        }
    }

    var activeDaysTitle: String {
        switch language {
        case .russian: return "Активные дни"
        case .english: return "Active Days"
        case .thai: return "วันที่แอคทีฟ"
        }
    }

    var stabilityTitle: String {
        switch language {
        case .russian: return "Стабильность"
        case .english: return "Stability"
        case .thai: return "ความสม่ำเสมอ"
        }
    }

    var behaviorTrendTitle: String {
        switch language {
        case .russian: return "Тренд поведения"
        case .english: return "Behavior Trend"
        case .thai: return "แนวโน้มพฤติกรรม"
        }
    }

    var monthCashFlowTitle: String {
        switch language {
        case .russian: return "Cash-flow месяца"
        case .english: return "Monthly Cash Flow"
        case .thai: return "กระแสเงินสดของเดือน"
        }
    }

    var monthIncomeTitle: String {
        switch language {
        case .russian: return "Доход"
        case .english: return "Income"
        case .thai: return "รายรับ"
        }
    }

    var monthExpenseTitle: String {
        switch language {
        case .russian: return "Расход"
        case .english: return "Expense"
        case .thai: return "รายจ่าย"
        }
    }

    var monthBalanceTitle: String {
        switch language {
        case .russian: return "Cash flow"
        case .english: return "Cash Flow"
        case .thai: return "กระแสเงินสด"
        }
    }

    var streakPulseTitle: String {
        switch language {
        case .russian: return "Серия"
        case .english: return "Streak"
        case .thai: return "สตรีค"
        }
    }

    func characterPulseText(_ state: BigPictureCharacterState) -> String {
        switch (language, state) {
        case (.russian, .flyingAway): return "Ты улетаешь..."
        case (.russian, .gatherUp): return "Соберись"
        case (.russian, .okay): return "Норм держишься"
        case (.russian, .underControl): return "Все под контролем"
        case (.russian, .master): return "Ты управляешь"
        case (.english, .flyingAway): return "You're drifting"
        case (.english, .gatherUp): return "Pull it together"
        case (.english, .okay): return "You're holding up"
        case (.english, .underControl): return "Under control"
        case (.english, .master): return "You're driving"
        case (.thai, .flyingAway): return "เริ่มหลุดแล้ว"
        case (.thai, .gatherUp): return "รวบสติหน่อย"
        case (.thai, .okay): return "ยังคุมได้อยู่"
        case (.thai, .underControl): return "อยู่ในการคุม"
        case (.thai, .master): return "คุณคุมเกมอยู่"
        }
    }

    var bigPictureScoreTitle: String {
        switch language {
        case .russian: return "Счёт"
        case .english: return "Score"
        case .thai: return "คะแนน"
        }
    }

    func bigPictureScoreText(_ score: Int) -> String {
        "\(score)/100"
    }

    func burnRateText(_ state: BigPictureBurnState) -> String {
        switch (language, state) {
        case (.russian, .quiet): return "Уровень: мягко"
        case (.russian, .warming): return "Уровень: стабильно"
        case (.russian, .tooFast): return "Ты растешь"
        case (.english, .quiet): return "Level: soft"
        case (.english, .warming): return "Level: steady"
        case (.english, .tooFast): return "You're growing"
        case (.thai, .quiet): return "ระดับ: เบา"
        case (.thai, .warming): return "ระดับ: คงที่"
        case (.thai, .tooFast): return "คุณกำลังโต"
        }
    }

    func spendTodayText(_ state: BigPictureSpendState) -> String {
        switch (language, state) {
        case (.russian, .calm): return "Спокойный день"
        case (.russian, .normal): return "Под контролем"
        case (.russian, .hot): return "День горячий"
        case (.english, .calm): return "Calm day"
        case (.english, .normal): return "Under control"
        case (.english, .hot): return "Heavy day"
        case (.thai, .calm): return "วันสบายๆ"
        case (.thai, .normal): return "คุมได้"
        case (.thai, .hot): return "วันหนัก"
        }
    }

    func alertText(_ state: BigPictureAlertState) -> String {
        switch (language, state) {
        case (.russian, .coffee): return "Кофе снова победил"
        case (.russian, .speed): return "Ты разогнался сегодня"
        case (.russian, .tinyExpenses): return "Слишком много мелочи"
        case (.russian, .steady): return "Неплохо держишься"
        case (.english, .coffee): return "Coffee won again"
        case (.english, .speed): return "You're speeding today"
        case (.english, .tinyExpenses): return "Too much small stuff"
        case (.english, .steady): return "You're holding up"
        case (.thai, .coffee): return "กาแฟชนะอีกแล้ว"
        case (.thai, .speed): return "วันนี้เร่งแรงไป"
        case (.thai, .tinyExpenses): return "ของจุกจิกเยอะไป"
        case (.thai, .steady): return "คุมได้ดีอยู่"
        }
    }

    func vsYesterdayText(_ state: BigPictureCompareState) -> String {
        switch (language, state) {
        case (.russian, .better): return "Меньше, чем вчера"
        case (.russian, .same): return "Как вчера"
        case (.russian, .worse): return "Больше, чем вчера"
        case (.english, .better): return "Less than yesterday"
        case (.english, .same): return "Same as yesterday"
        case (.english, .worse): return "More than yesterday"
        case (.thai, .better): return "วันนี้น้อยกว่าเมื่อวาน"
        case (.thai, .same): return "วันนี้เท่ากับเมื่อวาน"
        case (.thai, .worse): return "วันนี้มากกว่าเมื่อวาน"
        }
    }

    func activityText(_ state: BigPictureActivityLevel) -> String {
        switch (language, state) {
        case (.russian, .calm): return "Пока мало"
        case (.russian, .steady): return "Нормально"
        case (.russian, .strong): return "Очень активно"
        case (.english, .calm): return "Still low"
        case (.english, .steady): return "Doing okay"
        case (.english, .strong): return "Very active"
        case (.thai, .calm): return "ยังน้อยอยู่"
        case (.thai, .steady): return "กำลังโอเค"
        case (.thai, .strong): return "แอคทีฟมาก"
        }
    }

    func monthCashFlowText(_ state: BigPictureMonthCashFlowState) -> String {
        switch (language, state) {
        case (.russian, .positive): return "Пока в плюсе"
        case (.russian, .balanced): return "Почти в нуле"
        case (.russian, .negative): return "Месяц в минусе"
        case (.english, .positive): return "Still positive"
        case (.english, .balanced): return "Almost flat"
        case (.english, .negative): return "Month is negative"
        case (.thai, .positive): return "ยังเป็นบวก"
        case (.thai, .balanced): return "เกือบเท่าทุน"
        case (.thai, .negative): return "เดือนนี้ติดลบ"
        }
    }

    func streakPulseText(_ state: BigPictureStreakState) -> String {
        switch (language, state) {
        case (.russian, .risk): return "1 запись чтобы сохранить"
        case (.russian, .holding), (.russian, .habit): return "Серия сохранена"
        case (.english, .risk): return "1 entry to save it"
        case (.english, .holding), (.english, .habit): return "streak saved"
        case (.thai, .risk): return "อีก 1 รายการเพื่อรักษาไว้"
        case (.thai, .holding), (.thai, .habit): return "รักษาสตรีคแล้ว"
        }
    }

    func disciplineValue(_ state: BigPictureDisciplineState) -> String {
        switch (language, state) {
        case (.russian, .weak): return "weak"
        case (.russian, .normal): return "normal"
        case (.russian, .strong): return "strong"
        case (.english, .weak): return "weak"
        case (.english, .normal): return "normal"
        case (.english, .strong): return "strong"
        case (.thai, .weak): return "weak"
        case (.thai, .normal): return "normal"
        case (.thai, .strong): return "strong"
        }
    }

    func disciplineText(_ state: BigPictureDisciplineState) -> String {
        switch (language, state) {
        case (.russian, .weak): return "Пока слабо"
        case (.russian, .normal): return "Ритм собирается"
        case (.russian, .strong): return "Привычка держится"
        case (.english, .weak): return "Still weak"
        case (.english, .normal): return "Rhythm is building"
        case (.english, .strong): return "Habit is steady"
        case (.thai, .weak): return "ยังอ่อนอยู่"
        case (.thai, .normal): return "จังหวะเริ่มมา"
        case (.thai, .strong): return "นิสัยเริ่มนิ่ง"
        }
    }

    func stabilityValue(_ activeDaysCount: Int) -> String {
        switch language {
        case .russian: return "\(activeDaysCount) из 6 дней"
        case .english: return "\(activeDaysCount) of 6 days"
        case .thai: return "\(activeDaysCount) จาก 6 วัน"
        }
    }

    func stabilityText(_ state: BigPictureStabilityState) -> String {
        switch (language, state) {
        case (.russian, .weak): return "Мало дней с 2+"
        case (.russian, .close): return "Ритм уже лучше"
        case (.russian, .holding): return "Почти каждый день 2+"
        case (.english, .weak): return "Few 2+ days"
        case (.english, .close): return "Rhythm is better"
        case (.english, .holding): return "Almost every day is 2+"
        case (.thai, .weak): return "วัน 2+ ยังน้อย"
        case (.thai, .close): return "จังหวะดีขึ้นแล้ว"
        case (.thai, .holding): return "เกือบทุกวันเป็น 2+"
        }
    }

    func activeDaysValue(_ streak: Int) -> String {
        switch language {
        case .russian:
            let suffix: String
            let remainder10 = streak % 10
            let remainder100 = streak % 100
            if remainder10 == 1, remainder100 != 11 {
                suffix = "день"
            } else if (2...4).contains(remainder10), !(12...14).contains(remainder100) {
                suffix = "дня"
            } else {
                suffix = "дней"
            }
            return "\(streak) \(suffix) подряд"
        case .english: return "\(streak) days in a row"
        case .thai: return "\(streak) วันติด"
        }
    }

    func activeDaysText(_ state: BigPictureActiveDaysState) -> String {
        switch (language, state) {
        case (.russian, .starting): return "Пока без серии 2+"
        case (.russian, .building): return "Серия 2+ началась"
        case (.russian, .controlling): return "Сильная серия"
        case (.english, .starting): return "No 2+ streak yet"
        case (.english, .building): return "2+ streak started"
        case (.english, .controlling): return "Strong streak"
        case (.thai, .starting): return "ยังไม่มีสตรีค 2+"
        case (.thai, .building): return "สตรีค 2+ เริ่มแล้ว"
        case (.thai, .controlling): return "สตรีคแข็งแรง"
        }
    }

    func patternText(_ state: BigPicturePatternState) -> String {
        switch (language, state) {
        case (.russian, .morning): return "Чаще утром"
        case (.russian, .afternoon): return "Чаще днем"
        case (.russian, .evening): return "Чаще вечером"
        case (.russian, .night): return "Чаще ночью"
        case (.english, .morning): return "Mostly morning"
        case (.english, .afternoon): return "Mostly afternoon"
        case (.english, .evening): return "Mostly evening"
        case (.english, .night): return "Mostly night"
        case (.thai, .morning): return "คุณใช้เงินบ่อยสุดตอนเช้า"
        case (.thai, .afternoon): return "คุณใช้เงินบ่อยสุดตอนบ่าย"
        case (.thai, .evening): return "คุณใช้เงินบ่อยสุดตอนเย็น"
        case (.thai, .night): return "คุณใช้เงินบ่อยสุดตอนกลางคืน"
        }
    }

    func trendText(_ state: BigPictureTrendState) -> String {
        switch (language, state) {
        case (.russian, .improving): return "Пишешь чаще"
        case (.russian, .stable): return "Держишь темп"
        case (.russian, .rising): return "Ритм просел"
        case (.english, .improving): return "Logging more often"
        case (.english, .stable): return "Keeping the pace"
        case (.english, .rising): return "Your rhythm dipped"
        case (.thai, .improving): return "บันทึกถี่ขึ้น"
        case (.thai, .stable): return "ยังรักษาจังหวะได้"
        case (.thai, .rising): return "จังหวะคุณดรอปลง"
        }
    }

    func bigPictureStreakDetail(_ streakCount: Int) -> String {
        switch language {
        case .russian:
            let remainder10 = streakCount % 10
            let remainder100 = streakCount % 100
            let suffix: String

            if remainder10 == 1, remainder100 != 11 {
                suffix = "день"
            } else if (2...4).contains(remainder10), !(12...14).contains(remainder100) {
                suffix = "дня"
            } else {
                suffix = "дней"
            }

            return "\(streakCount) \(suffix) подряд"
        case .english: return "\(streakCount) days in a row"
        case .thai: return "\(streakCount) วันติด"
        }
    }
}

final class SettingsViewModel: ObservableObject {
    static let maxActiveCurrencies = 3
    static let supportedCurrencies = [
        "USD", "EUR", "GBP", "JPY", "CNY", "THB", "RUB", "VND", "USDT", "AUD",
        "CAD", "CHF", "SGD", "HKD", "NZD", "AED", "SAR", "QAR", "KWD", "BHD",
        "OMR", "JOD", "ILS", "TRY", "INR", "KRW", "TWD", "MYR", "IDR", "PHP",
        "PKR", "BDT", "LKR", "NPR", "KZT", "UZS", "GEL", "AMD", "AZN", "UAH",
        "PLN", "CZK", "HUF", "RON", "BGN", "RSD", "HRK", "DKK", "NOK", "SEK",
        "ZAR", "EGP", "MAD", "MXN", "BRL", "ARS", "CLP", "COP", "PEN", "NGN"
    ]
    static let defaultActiveCurrencies = ["USD", "THB", "RUB", "VND", "USDT", "EUR"]

    let availableLanguages = AppLanguage.allCases
    let supportedCurrencies = SettingsViewModel.supportedCurrencies
    let categoryIcons = [
        "fork.knife",
        "car.fill",
        "house.fill",
        "cart.fill",
        "bag.fill",
        "bolt.fill",
        "heart.fill",
        "gift.fill",
        "creditcard.fill",
        "airplane",
        "graduationcap.fill",
        "dollarsign.circle.fill",
        "briefcase.fill",
        "gamecontroller.fill",
        "sparkles"
    ]
    let categoryColors = [
        "#2A9D8F",
        "#F4A261",
        "#E76F51",
        "#E63946",
        "#457B9D",
        "#6D597A",
        "#3A86FF",
        "#06D6A0",
        "#FFBE0B",
        "#FB5607"
    ]
    let timezones = TimeZone.knownTimeZoneIdentifiers.sorted()

    init(container: DependencyContainer, currentLanguage: AppLanguage) {
        _ = container
        _ = currentLanguage
    }
}
