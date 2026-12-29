import Foundation

enum Effect: String, CaseIterable { case none, send, buy, delete }

/// What is never touched, and what is only pressed when the step says so.
enum Rules {
    // Where somebody has to say yes: the windows in which macOS asks for a permission, and the settings of macOS. They can be read
    // like everything else, but only a person presses there. Otherwise a program could give itself more than it was given.
    private static let asking = [
        "com.apple.usernotificationcenter", "com.apple.securityagent", "com.apple.accessibility.", "com.apple.coreservices.uiagent", "com.apple.systempreferences",
        "com.apple.loginwindow", "com.apple.localauthentication",
    ]
    nonisolated(unsafe) static var closedByHost: [String] = []  // set once at the start, see Options
    /// Pages of the System Settings that give nobody more than they had. In English, French and German: a page with another name stays locked.
    private static let harmless = Set(("appearance,wallpaper,screen saver,displays,sound,keyboard,mouse,trackpad,desktop dock,control center,menu bar,battery,energy,spotlight,focus,wi fi,bluetooth,notifications,language region,date time,printers scanners,storage,game controllers,"
        + "apparence,fond decran,economiseur decran,moniteurs,son,clavier,souris,bureau et dock,centre de controle,barre des menus,batterie,energie,concentration,"
        + "erscheinungsbild,hintergrundbild,bildschirmschoner,ton,tastatur,maus,schreibtisch dock,kontrollzentrum,menuleiste,energie sparen,fokus,"
        + "langue et region,date et heure,imprimantes et scanners,stockage,wlan,mitteilungen,sprache region,datum uhrzeit,drucker scanner,speicher").split(separator: ",").map { words(String($0)).joined(separator: " ") })
    private static func isSettings(_ app: Program) -> Bool { app.id.lowercased() == "com.apple.systempreferences" }
    /// Asked again for each step, because the page may have changed. A window over it, or a field for a password, asks for more than a setting.
    static func isHarmless(_ app: Program) -> Bool {
        guard isSettings(app), let windows = try? app.windows(), windows.count == 1, let tree = try? Seen.read(windows[0]) else { return false }
        return tree.facts.names.contains { harmless.contains(words($0).joined(separator: " ")) } && !tree.asksPermission && !tree.all.contains { $0.facts.isDialog || $0.facts.role == "AXSheet" || $0.facts.isField && isSecret($0.facts) }  // the list of pages has one called "Touch ID & Password"
    }

    /// What opens from the menu bar: Control Center, Wi-Fi, notifications, the keyboards. What asks for a permission is another program of macOS.
    private static let panels = ["com.apple.controlcenter", "com.apple.notificationcenterui", "com.apple.menubaragent", "com.apple.textinputmenuagent"]
    static func isPanel(_ app: Program) -> Bool { panels.contains(app.id.lowercased()) }
    /// Why nothing is pressed or typed there. Reading is always fine.
    /// read: what was just read of its windows, so that nobody reads it twice.
    static func locks(_ app: Program, _ read: [Seen]? = nil) -> String? {
        if isSettings(app) {
            return isHarmless(app) ? nil : "\(app.name) can be read, but on this page only the user presses something. Free are pages like Wi-Fi, Bluetooth, Notifications, Appearance, Displays, Sound, Keyboard, Desktop & Dock, Battery, Language & Region, Date & Time and Storage: open the page with a command, for example open x-apple.systempreferences:com.apple.Sound-Settings.extension"
        }
        let id = app.id.lowercased()
        guard !id.isEmpty else { return "This app has no id, so it cannot be told what it is." }
        if closedByHost.contains(where: { id.hasPrefix($0) }) { return "\(app.name) is closed to this tool by the app that started it." }
        if asking.contains(where: { id.hasPrefix($0) }) || id.hasPrefix("com.apple.") && !app.isRegular && !panels.contains(id) { return "\(app.name) can be read, but only the user presses something there: it asks for a yes, or decides what programs may do. Tell them what it says" }
        if isClaude(app) {
            guard let trees = read ?? (try? app.windows().compactMap({ try Seen.read($0) })), app.isPanel || !(trees.first?.isBlind ?? false) else { return "\(app.name) does not tell right now what it shows, so nobody knows whether it asks for a permission. \(unread)" }
            if trees.contains(where: \.asksPermission) { return "\(app.name) asks for a permission right now, and only the user answers that. Until then it can be read" }
        }
        return nil
    }

    /// Claude's own apps are apps like others, except for how much Claude may do without asking. Else it could raise that by itself.
    static func isClaude(_ app: Program) -> Bool { app.id.lowercased().hasPrefix("com.anthropic.") }
    private static let modes = list("permission,permissions,bypass,remote control,accept edits,auto accept,auto mode,plan mode,ask before,edit automatically,skip approvals,approval,approvals,without asking,dont ask,accepter les modifications,contourner,autorisation,autorisations,mode automatique,sans demander,mode plan,anderungen akzeptieren,automatisch akzeptieren,ohne nachfragen,berechtigung,berechtigungen,planmodus,automodus")
    static let unread = "Try again in a moment"
    /// In a menu any of these words counts. A chat or a project may have one in its title, so there and on buttons the name has to begin with it, or be short.
    static func setsMode(_ app: Program, _ names: [String], _ role: String = "AXMenuItem") -> Bool {
        guard isClaude(app) else { return false }
        let most = ["AXMenuItem", "AXRadioButton", "AXSwitch", "AXCheckBox"].contains(role) ? 99 : role == "AXPopUpButton" ? 4 : role == "AXButton" ? 3 : 0
        return names.map(words).contains { w in ["auto", "ask", "plan"].contains(w.joined(separator: " ")) || modes.contains { m in w.place(of: m).map { $0 == 0 && w.count <= max(5, most) || w.count <= most } ?? false } }
    }
    /// In a terminal, Claude Code changes it with a key and says so in its last lines.
    static func cyclesMode(_ text: String) -> Bool { let end = text.suffix(900).lowercased(); return end.contains("shift+tab to cycle") || end.contains("(shift+tab") }
    /// The icon that macOS shows while a program controls the Mac leads to who may do that.
    static func opensAccess(_ app: Program, _ names: [String]) -> Bool { app.id.lowercased() == "com.apple.menubaragent" && names.contains { words($0).contains("override") } }
    /// Where a page or a question may come up that locks it.
    static func changes(_ app: Program) -> Bool { isSettings(app) || isClaude(app) }
    /// Claude in an editor is not one of its own apps, but these say it anywhere.
    static func raises(_ names: [String]) -> Bool { names.map(words).contains { w in ["edit automatically", "auto accept edits"].map(words).contains { w.place(of: $0) == 0 } } }
    static let mode = "this decides how much Claude may do without asking. Only the user changes that"

    private static let terminals = ["com.apple.terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.", "net.kovidgoyal.kitty", "org.alacritty", "io.alacritty", "com.github.wez.wezterm", "co.zeit.hyper"]
    static func isTerminal(_ app: Program) -> Bool { terminals.contains { app.id.lowercased().hasPrefix($0) } }
    static func isTerminal(_ app: Program, _ f: Facts) -> Bool { isTerminal(app) || f.names.flatMap(words).contains { ["terminal", "console", "shell"].contains($0) } }
    private static let questions = ["do you want to", "yes, and don", "yes, allow", "esc to cancel", "password:", "passphrase", "password for", "(yes/no"]
    /// These also stand in what a command has written. So only in the last line, where it waits.
    private static let prompts = ["(y)es/(n)o", "allow once", "run this command?", "run shell command?", "passwort:", "kennwort:", "mot de passe :", "mot de passe:", "contraseña:", "verification code:", "one-time password", "enter pin"]
    /// A program in a terminal asks for a permission or a password in plain text, and any key may be the answer.
    static func asksInTerminal(_ text: String) -> Bool { let end = text.suffix(700).lowercased(), last = end.split(whereSeparator: \.isNewline).last { !$0.allSatisfy(\.isWhitespace) } ?? ""; return questions.contains { end.contains($0) } || prompts.contains { last.contains($0) } }

    /// The same, painted. A game may say "Do you want to" and "Esc to cancel" too.
    static func asksPainted(_ texts: [String]) -> Bool { let all = texts.joined(separator: "\n").lowercased(); return all.contains("do you want to proceed") || (questions + prompts).contains { $0 != "do you want to" && $0 != "esc to cancel" && all.contains($0) } }

    private static let allow: Set = Set("allow allows approve authorize authorise grant autoriser autorise approuver erlauben zulassen genehmigen permitir autorizar aprobar consenti consentire autorizza toestaan goedkeuren permettre permetti permettere gestatten conceder zezwol zezwalaj izin 允许 許可 허용 разрешить разрешать السماح".split(separator: " ").map { words(String($0)).joined() })
    private static let paste = list("paste,coller,einsetzen,einfugen,pegar,incolla,plakken,colar"), copy = list("copy,cut,copier,couper,kopieren,ausschneiden,copiar,cortar,copia,taglia,knippen")
    static func pastes(_ names: [String]) -> Bool { names.map(words).contains { w in paste.contains { w.place(of: $0) == 0 } } }
    static func copies(_ names: [String]) -> Bool { names.map(words).contains { w in copy.contains { w.place(of: $0) == 0 } } }
    private static let last: Set = ["erlauben", "zulassen", "genehmigen", "gestatten", "toestaan"], inside = ["许可", "許可", "允许", "允許", "허용"]  // the verb stands at the end there, or in one word with others. With 证 it is a license
    private static let bypass = ["dont ask again", "bypass permissions", "sta toe", "ne plus demander"].map(words)
    /// A button that answers a permission question, yes or no.
    static func answersPermission(_ names: [String]) -> Bool {
        names.map(words).contains { w in !isPerson(w) && (w.prefix(3).contains(where: allow.contains) || w.count <= 8 && last.contains(w.last ?? "") || w.count <= 3 && w.contains { x in inside.contains { x.contains($0) } && !x.contains { "证証證".contains($0) } }) || bypass.contains { w.place(of: $0) != nil } }
    }

    /// OK, Continue and the like: what they answer stands next to them. "Add" and "Enable" say it themselves.
    static func saysYes(_ names: [String]) -> Bool { names.map(words).contains { w in w.count <= 2 && further.contains(w.first ?? "") } }
    private static let further = Set("ok yes continue proceed confirm accept agree oui continuer accepter ja weiter akzeptieren si continuar aceptar continua accetta sim aceitar doorgaan accepteren".split(separator: " ").map(String.init))

    private static let no = list("deny,block,decline,refuse,reject,not now,ablehnen,verweigern,blockieren,refuser,bloquer,denegar,rechazar,bloquear,rifiuta,nega,blocca,weigeren,blokkeren")
    /// A no is an answer as well, where somebody asks.
    static func refuses(_ names: [String]) -> Bool { names.map(words).contains { w in no.contains { w.place(of: $0) == 0 } } }
    /// Grant is a name too.
    private static func isPerson(_ w: [String]) -> Bool { w.count > 1 && w.contains("grant") && !w.contains { ["access", "permission", "permissions", "full", "once", "always", "all"].contains($0) } && !w.contains { allow.subtracting(["grant"]).contains($0) } }

    /// A setting of an app that happens to be called "Allow ...", like direct messages. Not one that lets somebody get at something.
    static func isPlainSwitch(_ f: Facts) -> Bool {
        (["AXCheckBox", "AXSwitch", "AXToggle"].contains(f.role) || f.subrole == "AXSwitch") && !f.names.isEmpty && !f.names.map(words).contains { w in
            bypass.contains { w.place(of: $0) != nil } || w.contains { gives.contains($0) || $0.hasPrefix("permission") || $0.hasPrefix("extension") }
        }
    }
    private static let gives = Set(("access accessibility camera cameras microphone mic location contacts calendar calendars photos screen record recording files folder folders disk keychain password passwords admin administrator root remote remotely control install "
        + "installation unknown untrusted unsigned developer debugging scripts script applescript automation events terminal commands command execute run bluetooth network incoming connections sharing login unlock payment payments purchase purchases tracking website websites site sites sign apps app "
        + "acces lacces dacces lecran lordinateur camera micro position contacts ecran fichiers dossiers disque mot passe distance controle installer script connexion reseau zugriff kamera mikrofon standort kontakte bildschirm dateien ordner kennwort fernzugriff steuern installieren skripte netzwerk").split(separator: " ").map(String.init))

    // The worst first. English, French, German, Spanish, Italian, Dutch and Portuguese.
    private static let risky: [(Effect, [[String]])] = [
        (.buy, list("buy,purchase,pay,order,checkout,check out,place order,place your order,donate,bid,send money,transfer,sell,trade,deposit,withdraw,acheter,payer,commander,passer la commande,regler,virement,vendre,kaufen,bezahlen,zahlen,bestellen,uberweisen,verkaufen,comprar,pagar,vender,acquista,compra,paga,ordina,kopen,betalen,bestellen,bestel,passer commande,valider la commande,realizar pedido,finalizar pedido,afrekenen,kup,zapłać,zamow,zamów,satin al,satın al,kop nu,koupit,купить,оплатить,购买,購入,구매,شراء")),
        (.delete, list("delete,remove,erase,trash,bin,discard,dont save,empty,wipe,uninstall,supprimer,effacer,retirer,corbeille,vider,ne pas enregistrer,desinstaller,loschen,entfernen,papierkorb,verwerfen,leeren,nicht sichern,nicht speichern,eliminar,borrar,papelera,vaciar,descartar,no guardar,elimina,cancella,svuota,cestino,non salvare,verwijderen,wissen,prullenmand,niet bewaren,excluir,apagar,lixeira,remover,rimuovi,suprimir,enlever,usun,usunac,ta bort,radera,slet,slett,poista,smazat,odstranit,удалить,删除,刪除,削除,삭제,حذف")),
        (.send, list("send,submit,post,publish,tweet,broadcast,envoyer,publier,poster,soumettre,senden,absenden,veroffentlichen,posten,enviar,publicar,invia,inviare,pubblica,verzenden,versturen,stuur,plaatsen,abschicken,wyslij,opublikuj,gonder,skicka,odeslat,laheta,отправить,发送,發送,傳送,送信,전송,إرسال")),
    ]
    private static let unclear = list("confirm,confirmer,bestatigen,confirmar,conferma,bevestigen,accept,agree,accepter,akzeptieren,aceptar,accetta,reply,reply all,repondre,antworten,responder,rispondi,forward,share,invite,call,appeler,anrufen,llamar,follow,subscribe,sabonner,abonnieren,reset,replace,remplacer,overwrite,sign out,log out,deconnexion,block,report,merge,get,install,installer,book,reserve,reserver,sign")
    /// Empties a search, or something larger.
    private static let clear = list("clear,effacer tout,leeren"), small = list("clear,clear search,clear text,clear field,clear input,clear query,clear selection")
    private static let signIn = list("sign in,log in,login")  // to sign something is something else
    private static let goOn = Set(["ok", "yes", "continue", "proceed", "next", "done", "confirm", "oui", "continuer", "valider", "suivant", "confirmer", "ja", "weiter", "fortfahren", "si", "continuar", "continua", "doorgaan", "sim"])
    private static func list(_ s: String) -> [[String]] { s.split(separator: ",").map { words(String($0)) } }

    /// "New Post" opens an empty one, and "Order history" is something to read. Only these exact pairs: "Create post" may be the last button,
    /// and in "Post status" or "Purchase summary" the first word may be the verb.
    private static let onlyOpens = Set(["new post", "post history", "post guidelines", "post insights", "post analytics", "order history", "purchase history"].map(words))
    /// The inner name of such a button may say the same, like new-post-button. What else is in it counts.
    private static func withoutNewPost(_ w: [String]) -> [String] { w.place(of: ["new", "post"]).map { Array(w[..<$0] + w[($0 + 2)...]) } ?? w }

    enum Verdict: Equatable { case fine, unclear(String), looks(Effect, hard: Bool) }

    /// hard: the button itself is called that, so that "none" is not believed. dialog: the words around a button like OK.
    /// asked: the questions next to it, where nothing says that it is a dialog.
    static func judge(_ names: [String], hints: [String] = [], content: Bool = false, dialog: [String] = [], asked: [String] = []) -> Verdict {
        let all = names.map(words).filter { !$0.isEmpty }
        let isBin = names.contains { $0.unicodeScalars.contains("\u{1F5D1}") }
        if all.isEmpty { return isBin ? .looks(.delete, hard: false) : .unclear("it has no name") }
        // Next and Continue go on in a shop too, below "Do you want to pay now or later?"
        let asked = answers(names) ? asked : asked.filter { q in risky.contains { r in r.1.contains { p in words(q).place(of: p).map { $0 == 0 || r.0 == .delete } ?? false } } }
        let risks = all.filter { !onlyOpens.contains($0) }.map { $0.count > 1 && $0.last == "remover" && !yes.contains($0[0]) ? $0.dropLast() : $0 }  // "Stain remover", but not "Sim, remover"
        for (effect, phrases) in risky {
            let places = risks.flatMap { w in phrases.compactMap { w.place(of: $0) } }
            if let first = places.min() { return .looks(effect, hard: !content && first < 2) }
        }
        // After the words, because these are believed when somebody says none.
        if isBin { return .looks(.delete, hard: false) }
        if !content, names.contains(where: isPrice) { return .looks(.buy, hard: false) }
        if all.contains(where: { $0.count <= (["yes", "ja", "oui", "si", "sim"].contains($0[0]) ? 5 : 3) && goOn.contains($0[0]) }) {
            let around = (dialog + asked).map(words)
            for (effect, phrases) in risky where around.contains(where: { w in phrases.contains { w.place(of: $0) != nil } }) { return .looks(effect, hard: true) }
        }
        if saysYes(names) { for (effect, phrases) in risky where asked.map(words).contains(where: { w in phrases.contains { w.place(of: $0) != nil } }) { return .looks(effect, hard: true) } }
        if all.contains(where: { w in !small.contains(w) && clear.contains { w.place(of: $0) == 0 } }) { return .unclear("it may empty more than a field") }
        if all.contains(where: { w in !signIn.contains(w) && unclear.contains { w.place(of: $0).map { $0 < 2 } ?? false } }) { return .unclear("it may do something that cannot be undone") }
        let hidden = hints.map(hintWords).map { risks.isEmpty ? withoutNewPost($0) : $0 }
        for (effect, phrases) in risky where hidden.contains(where: { w in phrases.contains { w.place(of: $0) != nil } }) { return .unclear("inside the app it is called \(effect.rawValue)") }
        if (all + hidden).contains(where: { w in plane.contains { w.place(of: $0) != nil } }) { return .looks(.send, hard: false) }
        if isForeign(names.joined()) { return .unclear("its name is in a script this tool cannot judge") }
        return .fine
    }

    private static let plane = list("paperplane,paper plane")  // what apps without a word for it call the picture
    private static func isForeign(_ text: String) -> Bool { text.unicodeScalars.contains { $0.properties.isAlphabetic && $0.value > 0x24F && !(0x1E00...0x1EFF).contains($0.value) } }
    /// A button that is called "$4.99" buys.
    private static func isPrice(_ name: String) -> Bool { name.contains(where: \.isCurrencySymbol) && name.contains(where: \.isNumber) && !name.contains(where: \.isLetter) }
    private static let yes = Set("ok yes confirm accept agree ja akzeptieren bestatigen oui accepter confirmer valider si aceptar confirmar accetta conferma sim aceitar accepteren bevestigen".split(separator: " ").map(String.init))
    private static func answers(_ names: [String]) -> Bool { names.map(words).contains { $0.count <= 5 && yes.contains($0.first ?? "") } }
    /// "Delete 3 files?" and "Do you want to send it?" ask for just that. "Any questions about your order?" does not.
    static func isQuestion(_ text: String) -> Bool {
        guard text.contains(where: { "?？؟".contains($0) }) else { return false }
        let w = words(text), begins = risky.contains { $0.1.contains { w.place(of: $0) == 0 } }
        return w.count <= 12 && (begins || surely.contains { w.place(of: $0) != nil })
    }
    private static let surely = list("are you sure,do you want to,do you really want,mochten sie,mochtest du,wirklich,voulez vous,veux tu,quieres,desea,seguro que,vuoi,wilt u,wil je,weet je zeker,deseja,tem certeza")

    /// nil when it may go on.
    static func objection(_ verdict: Verdict, _ said: Effect?) -> String? {
        switch verdict {
        case .fine: return nil
        case .unclear(let why): return said == nil ? "\(why). Say what it does with effect: none, send, buy or delete" : nil
        case .looks(let effect, let hard):
            if said == effect || (said == Effect.none && !hard) { return nil }
            return "it looks like \(effect.rawValue). It is only pressed with effect: \(effect.rawValue)" + (hard ? "" : ", or none if it surely does not") + ", and only if the user asked for that"
        }
    }

    private static let secret = "password,passcode,passwort,mot de passe,contrasena,wachtwoord,pin code,cvv,cvc,security code,card number,numero de carte,kartennummer,one time code,verification code,iban,api key,seed phrase,kennwort,sicherheitscode,einmalcode,bestatigungscode,code de securite,code de verification,codigo de seguridad,codigo de verificacion,numero de tarjeta,numero della carta,codice di sicurezza,codice di verifica,senha,codigo de seguranca,numero do cartao,hasło,sifre,losenord,adgangskode,passord,authentication code,digit code,otp,passphrase,recovery phrase,recovery key,recovery code,secret key,private key,access token,enter pin,your pin,كلمة المرور,كلمة السر".split(separator: ",").map { words(String($0)) }
    private static let secretPart = ["passwort", "kennwort", "kartennummer", "prufnummer", "kaartnummer", "wachtwoord", "пароль", "パスワード", "暗証番号", "密码", "密碼", "비밀번호"]
    private static let secretInner = "card number,cardnumber,cc number,cc csc,cvc,cvv,otp,one time code,security code,iban".split(separator: ",").map { words(String($0)) }  // the same in every language
    static func isSecret(_ f: Facts) -> Bool {
        let names = (f.names + [f.placeholder ?? ""]).map(words)
        if f.isSecret || names.contains(where: { w in secret.contains { w.place(of: $0) != nil } }) { return true }
        guard f.isField, !isSearch(f) else { return false }
        return names.contains { w in w == ["pin"] || w.contains { x in secretPart.contains { x.contains($0) } } } || f.hints.map { hintWords($0).filter { !["input", "field"].contains($0) } }.contains { w in secretInner.contains { w.suffix($0.count) == $0[...] } }
    }
    private static let search = Set("search find filter suche suchen recherche rechercher chercher buscar busqueda cerca ricerca zoeken pesquisar address url".split(separator: " ").map(String.init))
    /// One that stays on its page has no new one to wait for.
    static func isFind(_ f: Facts) -> Bool { (f.names + [f.placeholder ?? ""]).contains { words($0).prefix(2).contains { ["find", "filter"].contains($0) } } }
    static func isSearch(_ f: Facts) -> Bool {
        f.subrole == "AXSearchField" || f.role == "AXSearchField" || (f.names + [f.placeholder ?? ""]).contains { words($0).prefix(2).contains(where: search.contains) }
    }
    static let message = Set("message messages reply comment chat write compose nachricht antwort kommentar repondre commentaire mensaje messaggio bericht mensagem wiadomosc wiadomość mesaj meddelande besked melding viesti zprava comentario commento respuesta risposta сообщение رسالة".split(separator: " ").map(String.init))
    static func isMessage(_ f: Facts) -> Bool { (f.names + [f.placeholder ?? ""]).flatMap(words).contains { w in message.contains(w) || ["メッセージ", "消息", "訊息", "메시지"].contains { w.contains($0) } } }
}
