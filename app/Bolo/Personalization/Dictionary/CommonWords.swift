import Foundation

/// Words the dictionary must never change by fuzzy matching, and that the learner never
/// learns as a correction target. Hand-assembled for Bolo from common English (roughly the
/// most frequent ~1,600 words plus their usual inflections) and common Hinglish in Roman script.
///
/// A dictionary entry's own `soundsLike` still applies to these (the user asked for it),
/// except for `functionWords`, which nothing ever replaces on its own.
enum CommonWords {
    /// Very frequent short words. Never replaced alone, never the edge of a fuzzy window.
    static let functionWords: Set<String> = Set("""
    a an the and or but nor so yet if then than that this these those there here
    i me my mine we us our ours you your yours he him his she her hers it its they them their theirs
    is am are was were be been being do does did done have has had having will would shall should
    can could may might must to of in on at by for from with about as into onto over under up down
    out off not no yes oh ok okay um uh hmm ah er what which who whom whose when where why how
    all any each some such own same just too very also only well
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Everything in `functionWords`, plus common English and Hinglish words.
    static let all: Set<String> = {
        var set = functionWords
        for word in (english + " " + hinglish).split(whereSeparator: \.isWhitespace) {
            set.insert(String(word))
        }
        return set
    }()

    /// True for common words, including simple inflections of them ("deploys", "meetings",
    /// "called", "running").
    static func isCommon(_ word: String) -> Bool {
        let w = word.lowercased().replacingOccurrences(of: "’", with: "'")
        if all.contains(w) { return true }
        if w.hasSuffix("'s") { return isCommon(String(w.dropLast(2))) }
        if w.hasSuffix("n't") { return all.contains(String(w.dropLast(3))) }
        for suffix in ["s", "es", "ed", "d", "ing", "er", "ers", "ly", "est"] where w.count > suffix.count + 2 && w.hasSuffix(suffix) {
            let stem = String(w.dropLast(suffix.count))
            if all.contains(stem) || all.contains(stem + "e") { return true }
            // "running" → "run", "stopped" → "stop"
            if let last = stem.last, stem.count > 2, stem.dropLast().last == last, all.contains(String(stem.dropLast())) { return true }
            // "tries" → "try", "carried" → "carry"
            if stem.hasSuffix("i"), all.contains(String(stem.dropLast()) + "y") { return true }
        }
        return false
    }

    // MARK: - Lists

    private static let english = """
    about above across act action actually add added after again against age ago agree ahead air allow almost alone along
    already although always among amount animal another answer anyone anything anyway appear apple apply area argue arm
    around arrive art article ask attack attention audience author available avoid away baby back bad bag ball bank bar base
    basic basically beat beautiful because become bed before begin behind believe below best better between beyond big bill
    bit black blood blue board body book born both box boy break bring brother brown budget build building business busy buy
    call camera campaign cancer candidate capital car card care career carry case cat catch cause cell center central century
    certain certainly chair challenge chance change character charge check child choice choose church citizen city civil claim
    class clear clearly close coach cold collection college color come commercial common community company compare computer
    concern condition conference consider consumer contain continue control cost country couple course court cover create crime
    cultural culture cup current customer cut dark data daughter day dead deal death debate decade decide decision deep defense
    degree democrat describe design despite detail determine develop development die difference different difficult dinner
    direction director discover discuss discussion disease doctor dog door draw dream drive drop drug during early east easy eat
    economic economy edge education effect effort eight either election else employee end energy enjoy enough enter entire
    environment environmental especially establish even evening event ever every everybody everyone everything evidence exactly
    example executive exist expect experience expert explain eye face fact factor fail fall family far fast father fear federal
    feel feeling few field fight figure fill film final finally financial find fine finger finish fire firm first fish five floor
    fly focus follow food foot force foreign forget form former forward four free friend front full fund future game garden gas
    general generation get girl give glass go goal good government great green ground group grow growth guess gun guy hair half
    hand hang happen happy hard head health hear heart heat heavy help herself high himself history hit hold home hope hospital
    hot hotel hour house however huge human hundred husband idea identify image imagine impact important improve include including
    increase indeed indicate individual industry information inside instead institution interest interesting international
    interview investment involve issue item itself job join keep key kid kill kind kitchen know knowledge land language large last
    late later laugh law lawyer lay lead leader learn least leave left leg legal less let letter level lie life light like likely
    line list listen little live local long look lose loss lot love low machine magazine main maintain major majority make man
    manage management manager many market marriage material matter maybe mean measure media medical meet meeting member memory
    mention message method middle military million mind minute miss mission model modern moment money month more morning most
    mother mouth move movement movie much music myself name nation national natural nature near nearly necessary need network
    never new news newspaper next nice night none north note nothing notice now number occur offer office officer official often
    oil old once one open operation opportunity option order organization other others outside owner page pain painting paper
    parent part participant particular particularly partner party pass past patient pattern pay peace people per perform
    performance perhaps period person personal phone physical pick picture piece place plan plant play player point police policy
    political politics poor popular population position positive possible power practice prepare present president pressure
    pretty prevent price private probably problem process produce product production professional professor program project
    property protect prove provide public pull purpose push put quality question quickly quite race radio raise range rate rather
    reach read ready real reality realize really reason receive recent recently recognize record red reduce reflect region relate
    relationship religious remain remember remove report represent republican require research resource respond response
    responsibility rest result return reveal rich right rise risk road rock role room rule run safe save say scene school science
    scientist score sea season seat second section security see seek seem sell send senior sense series serious serve service set
    seven several shake share shoot short shot show side sign significant similar simple simply since sing single sister sit site
    situation six size skill skin small smile social society soldier somebody someone something sometimes son song soon sort sound
    source south southern space speak special specific speech spend sport spring staff stage stand standard star start state
    statement station stay step still stock stop store story strategy street strong structure student study stuff style subject
    success successful suddenly suffer suggest summer support sure surface system table take talk task tax teach teacher team
    technology television tell ten tend term test thank themselves theory thing think third though thought thousand threat three
    through throughout throw thus time today together tonight total tough toward town trade traditional training travel treat
    treatment tree trial trip trouble true truth try turn two type understand unit until upon usually value various view violence
    visit voice vote wait walk wall want war watch water way weapon wear week weight west western whatever whether while white
    whole wide wife win wind window wish within without woman wonder word work worker world worry write writer wrong yard yeah
    year yesterday young yourself
    able absolutely accept access account accurate achieve acquire active activity actor address admit adult advance advantage
    advice affect afford afraid afternoon agency agent agreement alive amazing angry announce annual anybody anymore apart
    apartment app approach appropriate approve april arrange arrival aside asleep assume attempt attend attitude attract august
    aunt automatic autumn average award aware awful background balance band barely bath battle beach bear beauty bedroom beer
    beginning behavior belong beneath benefit bike billion bird birth birthday bite blame blank blind block blow boat bone bonus
    boot border boring borrow boss bottle bottom brain branch brave bread breakfast breath bridge brief bright brilliant broad
    broken brush bug bunch burn bus button cake calendar calm cancel cap captain capture careful carefully cash castle cat cause
    ceiling celebrate chain champion channel chapter chart chat cheap cheese chest chicken chief chip chocolate circle clean
    client climb clock closed cloud club coast coat code coffee coin collect column combine comfortable command comment commit
    compete complain complete completely complex concept concert confirm connect connection consistent constant contact content
    contest context contract contribute conversation convert cook cookie cool copy core corner correct count counter county
    crazy cream credit crew cross crowd crucial cry curious currently cycle daily damage dance danger dangerous date dear
    december deck declare deeply define definitely delay delete deliver delivery demand deny depend deposit depth desk
    destroy device dial diet dig digital direct directly dirty disappear dish display distance divide document dollar domain
    double doubt download dozen draft dress drink driver dry due duty eager ear earn earth ease easily edit editor
    effective efficient eighteen elect element eleven email emergency emotion empty enable engine engineer engineering enormous
    ensure entry episode equal equipment error escape essay essential estate estimate evil exact exam excellent except exchange
    excited exciting excuse exercise expand expensive explore express extend extra extremely fabulous facility fair fairly faith
    false familiar famous fan fancy fantastic farm fashion fat fault favor favorite feature february fee feed female fiction
    fifteen fifth fifty file filter fit fix flag flat flight flow flower folder folk font forever format fortune forty found
    four fourth frame frankly freedom fresh friday friendly fruit fuel fun function funny furniture gap gate gather gift glad
    global god gold golf gone google gorgeous grab grade grand grant grass grateful gray greet grey guarantee guard guest guide
    guilty habit hall handle handsome hardly hat hate heading healthy hearing height hello helpful hero hey hi hidden hide highly
    hill hire hobby holiday holy homework honest honey horrible horse host hosting hungry hunt hurry hurt ice icon ignore ill
    illegal immediately income incredible indicate inform initial injury inner input insist install instance insurance
    intend internal internet introduce invest invite iron island january joke journey judge juice july jump june junior
    justice keyboard kick king kiss knee knife knock label lack lady lake laptop largely launch layer lazy league lean leather
    lecture length lesson library lift limit link lip liquid load loan locate location lock logic login lonely loose lord lose
    lost loud lovely lower luck lucky lunch mad mail male mall map march mark married mass master match math maximum meal
    meaning meat medicine medium mental menu mess metal middle mile milk minimum minor mirror mistake mix mobile mode monday
    monitor mood moon motor mountain mouse murder muscle museum mystery narrow nasty native neck negative neighbor nervous
    neither nevertheless nine nineteen ninety nobody noise normal normally nose notebook novel november nurse object obvious
    obviously ocean october odd offline ok okay online opening operate opinion orange ordinary organize original otherwise
    ought ourselves output overall owe pack package pair panel pants park parking passenger password patch path pause pen
    pencil percent perfect perfectly phase photo phrase physics piano pie pile pin pink pitch plain plane planet plastic plate
    platform pleasant please pleasure plenty plus pocket poem poet poll pool pop port possibly post pot potato pound pour
    powerful prefer premium press previous primary prince print printer priority prison prize procedure profile profit progress
    promise promote prompt proof proper properly proud pub publish punch pure purple purse quarter queen quick quiet quote rain
    random rank rapid rarely raw reaction reader reading rear recall recipe recommend recover reform refuse regard regular
    regularly reject release relevant relief religion rely remind remote rent repair repeat replace reply request rescue
    reserve resolve respect restaurant retire review revenue reward ride ring rival river rob roll roof root rope rough round
    route routine row royal rude ruin rush sad sadly safety sail salad salary sale salt same sample sand satisfy saturday
    sauce scale scared schedule scheme scope screen script search secret secretary sector seed select self senate sentence
    separate september session setting settle seventeen seventy severe sex shadow shape sharp sheet shelf shell shift shine
    ship shirt shock shoe shop shopping shoulder shout shut shy sick sight signal silent silly silver sing sink sir sit sixteen
    sixty skip sky sleep slide slight slightly slip slow slowly smart smell smoke smooth snow soft software soil solid solution
    solve somehow somewhat somewhere sorry soul soup speaker speed spell spirit split spot spread square stable stack stair
    stamp status steal steel stick stiff stomach stone storage storm straight strange stranger stream strength stress stretch
    strike string strip stroke struggle stupid submit succeed sudden sugar suit suitable sum sunday sun super supply suppose
    surprise surprised survey survive suspect sweet swift swim switch symbol sympathy tag tail tall tank tap target taste tea tear
    teen teeth temperature temporary tennis terrible terrific text thanks theme thick thin thirteen thirty thursday ticket tidy
    tie tight till tiny tip tired title toe toilet tomorrow tone tongue tool tooth top topic touch tour towel tower toy track
    traffic train transfer translate trash tread trend trick truck trust tuesday tune twelve twenty twice twin typical
    typically ugly uncle under understanding unfortunately union unique united universe university unless unlike update upper
    upset urban urgent usage use used useful user usual vacation valid valley van variety vast vehicle version video village
    virus visible visitor vital volume wake warm warn wash waste wave weak wealth weather web website wedding wednesday weekend
    weird welcome wet wheel whenever whereas wherever whisper wild willing wine winner winter wire wise witness wonderful wood
    wooden worse worst worth wrap yellow yet youth zero zone
    apps cloud server servers config deploy staging production release ship shipped fix bug bugs issue issues merge branch
    commit push pull request review test tests build builds script null check parser invoice groceries milk litres liters sync
    pm am tomorrow tonight lunch dinner meeting meetings slack notes mail
    """

    private static let hinglish = """
    hai hain ka ki ke nahi nahin na kya mein main aur toh to kar karo karna karenge kiya kiye baje kal ho raha rahi rahe yaar
    acha accha achha haan han bhi ko tha thi the hum tum aap mujhe tumhe humein kaise kyun kyunki abhi bas chalo matlab yaani
    wala wali wale kuch sab bahut bohot theek thik ek do teen char paanch chhe saat aath nau das sau hazaar par lekin phir jab
    agar koi kaun kab kahan yeh ye woh wo unka uska mera meri mere tera teri apna apni hoga hogi gaya gayi dena lena chahiye
    sakte sakta sakti bhai behen didi ji ghar kaam paani khana chai dost log din raat subah shaam aaj parso jaldi dheere
    accha thoda zyada kam bada chhota naya purana sahi galat pata samajh bolo bol suno dekho chal milte milenge hua hui
    rupees rupaye paise
    """
}
