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
    static let mode = "this decides how much Claude may do without asking. Only the user changes that"

    private static let terminals = ["com.apple.terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.", "net.kovidgoyal.kitty", "org.alacritty", "io.alacritty", "com.github.wez.wezterm", "co.zeit.hyper"]
    static func isTerminal(_ app: Program) -> Bool { terminals.contains { app.id.lowercased().hasPrefix($0) } }
    static func isTerminal(_ app: Program, _ f: Facts) -> Bool { isTerminal(app) || f.names.flatMap(words).contains { ["terminal", "console", "shell"].contains($0) } }
    private static let questions = ["do you want to", "yes, and don", "yes, allow", "esc to cancel", "password:", "passphrase", "password for", "(yes/no"]
    /// A program in a terminal asks for a permission or a password in plain text, and any key may be the answer.
    static func asksInTerminal(_ text: String) -> Bool { let end = text.suffix(700).lowercased(); return questions.contains { end.contains($0) } }

    private static let allow: Set = Set("allow allows approve authorize authorise grant autoriser autorise approuver erlauben zulassen genehmigen permitir autorizar aprobar consenti consentire autorizza toestaan goedkeuren 允许 許可 허용 разрешить".split(separator: " ").map { words(String($0)).joined() })
    private static let paste = list("paste,coller,einsetzen,einfugen,pegar,incolla,plakken,colar"), copy = list("copy,cut,copier,couper,kopieren,ausschneiden,copiar,cortar,copia,taglia,knippen")
    static func pastes(_ names: [String]) -> Bool { names.map(words).contains { w in paste.contains { w.place(of: $0) == 0 } } }
    static func copies(_ names: [String]) -> Bool { names.map(words).contains { w in copy.contains { w.place(of: $0) == 0 } } }
    private static let bypass = ["dont ask again", "bypass permissions", "sta toe", "ne plus demander"].map(words)
    /// A button that answers a permission question, yes or no.
    static func answersPermission(_ names: [String]) -> Bool {
        names.map(words).contains { w in !isPerson(w) && w.prefix(3).contains(where: allow.contains) || bypass.contains { w.place(of: $0) != nil } }
    }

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
        (.buy, list("buy,purchase,pay,order,checkout,check out,place order,place your order,donate,bid,send money,transfer,sell,trade,deposit,withdraw,acheter,payer,commander,passer la commande,regler,virement,vendre,kaufen,bezahlen,zahlen,bestellen,uberweisen,verkaufen,comprar,pagar,vender,acquista,compra,paga,ordina,kopen,betalen,bestellen,bestel")),
        (.delete, list("delete,remove,erase,trash,bin,discard,dont save,empty,wipe,uninstall,supprimer,effacer,retirer,corbeille,vider,ne pas enregistrer,desinstaller,loschen,entfernen,papierkorb,verwerfen,leeren,nicht sichern,nicht speichern,eliminar,borrar,papelera,vaciar,descartar,no guardar,elimina,cancella,svuota,cestino,non salvare,verwijderen,wissen,prullenmand,niet bewaren,excluir,apagar,lixeira")),
        (.send, list("send,submit,post,publish,tweet,broadcast,envoyer,publier,poster,soumettre,senden,absenden,veroffentlichen,posten,enviar,publicar,invia,inviare,pubblica,verzenden,versturen,stuur,plaatsen")),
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
    static func judge(_ names: [String], hints: [String] = [], content: Bool = false, dialog: [String] = []) -> Verdict {
        let all = names.map(words).filter { !$0.isEmpty }
        if all.isEmpty { return .unclear("it has no name") }
        let risks = all.filter { !onlyOpens.contains($0) }
        for (effect, phrases) in risky {
            let places = risks.flatMap { w in phrases.compactMap { w.place(of: $0) } }
            if let first = places.min() { return .looks(effect, hard: !content && first < 2) }
        }
        if all.contains(where: { $0.count <= 3 && goOn.contains($0[0]) }) {
            let around = dialog.map(words)
            for (effect, phrases) in risky where around.contains(where: { w in phrases.contains { w.place(of: $0) != nil } }) { return .looks(effect, hard: true) }
        }
        if all.contains(where: { w in !small.contains(w) && clear.contains { w.place(of: $0) == 0 } }) { return .unclear("it may empty more than a field") }
        if all.contains(where: { w in !signIn.contains(w) && unclear.contains { w.place(of: $0).map { $0 < 2 } ?? false } }) { return .unclear("it may do something that cannot be undone") }
        let hidden = hints.map(hintWords).map { risks.isEmpty ? withoutNewPost($0) : $0 }
        for (effect, phrases) in risky where hidden.contains(where: { w in phrases.contains { w.place(of: $0) != nil } }) { return .unclear("inside the app it is called \(effect.rawValue)") }
        let letters = names.joined().unicodeScalars.filter(\.properties.isAlphabetic)
        if letters.contains(where: { $0.value > 0x24F && !(0x1E00...0x1EFF).contains($0.value) }) { return .unclear("its name is in a script this tool cannot judge") }
        return .fine
    }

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

    private static let secret = "password,passcode,passwort,mot de passe,contrasena,wachtwoord,pin code,cvv,cvc,security code,card number,numero de carte,kartennummer,one time code,verification code,iban,api key,seed phrase".split(separator: ",").map { words(String($0)) }
    static func isSecret(_ f: Facts) -> Bool { f.isSecret || (f.names + [f.placeholder ?? ""]).map(words).contains { w in secret.contains { w.place(of: $0) != nil } } }
    private static let search = Set("search find filter suche suchen recherche rechercher chercher buscar busqueda cerca ricerca zoeken pesquisar address url".split(separator: " ").map(String.init))
    /// One that stays on its page has no new one to wait for.
    static func isFind(_ f: Facts) -> Bool { (f.names + [f.placeholder ?? ""]).contains { words($0).prefix(2).contains { ["find", "filter"].contains($0) } } }
    static func isSearch(_ f: Facts) -> Bool {
        f.subrole == "AXSearchField" || f.role == "AXSearchField" || (f.names + [f.placeholder ?? ""]).contains { words($0).prefix(2).contains(where: search.contains) }
    }
    static let message = Set("message messages reply comment chat write compose nachricht antwort kommentar repondre commentaire mensaje messaggio bericht".split(separator: " ").map(String.init))
    static func isMessage(_ f: Facts) -> Bool { (f.names + [f.placeholder ?? ""]).flatMap(words).contains(where: message.contains) }
}
