"""Text normalisation for scoring. Same function on reference and hypothesis.

English (normalise_en):
  1. NFKC, lowercase; "&" -> "and", "%" -> "percent", "$60" -> "60 dollars", "£5" -> "5 pounds".
  2. Numbers spelled out with num2words: "11th" -> "eleventh", "3.5" -> "three point five",
     "1,200" -> "one thousand two hundred"; 4-digit 1100-1999 read as years ("nineteen ninety").
  3. Abbreviations: mr/mrs/dr/st -> mister/missus/doctor/saint; "ok" -> "okay"; "etc" -> "et cetera".
  4. British spellings -> American (small list: colour, organise, centre, ...) so UK/US spelling is
     not counted as an error.
  5. Common contractions expanded on both sides ("I'm" -> "i am", "can't" -> "can not").
     Hyphens become spaces; all other punctuation and apostrophes removed ("there's" -> "theres").
  6. Hesitations removed: um, uh, er, erm, hmm, ah.

Hinglish (normalise_hinglish):
  References are MUCS 2021: Hindi words in Devanagari, some English words in Latin script and
  many English loanwords also in Devanagari. Every Devanagari word (in refs AND in hypotheses that
  output Devanagari) goes through romanise(), a deterministic "casual Hinglish" romaniser:
  aa->a for the matra, ii->i, uu->u, nasal marks -> n, word-final inherent schwa dropped
  ("स्वागत" -> "swagat", "सीखेंगे" -> "sikhenge"). Then English steps 1, 2, 5.
  loose_key() is a phonetic key used for the "loose" WER: it collapses spelling variants that
  people use interchangeably when typing Hinglish (aa/a, ee/i, oo/u, w/v, z/j, ph/f, dropped h
  after consonants, doubled letters, ai/e, au/o, final h).
"""
import re
import unicodedata

from num2words import num2words

UK_US = {
    "colour": "color", "colours": "colors", "favourite": "favorite", "favour": "favor", "honour": "honor",
    "behaviour": "behavior", "neighbour": "neighbor", "neighbours": "neighbors", "labour": "labor",
    "humour": "humor", "rumour": "rumor", "centre": "center", "centres": "centers", "theatre": "theater",
    "metre": "meter", "metres": "meters", "litre": "liter", "organise": "organize", "organised": "organized",
    "organisation": "organization", "realise": "realize", "realised": "realized", "recognise": "recognize",
    "recognised": "recognized", "apologise": "apologize", "analyse": "analyze", "travelled": "traveled",
    "travelling": "traveling", "cancelled": "canceled", "programme": "program", "programmes": "programs",
    "defence": "defense", "licence": "license", "grey": "gray", "cheque": "check", "jewellery": "jewelry",
    "tyre": "tire", "tyres": "tires", "aluminium": "aluminum", "mum": "mom", "catalogue": "catalog",
    "dialogue": "dialog", "practise": "practice", "storey": "story", "plough": "plow", "whilst": "while",
}
ABBR = {"mr": "mister", "mrs": "missus", "dr": "doctor", "st": "saint", "ok": "okay", "etc": "et cetera",
        "vs": "versus", "&": "and"}
CONTRACTIONS = {
    "i'm": "i am", "you're": "you are", "we're": "we are", "they're": "they are", "it's": "it is",
    "that's": "that is", "there's": "there is", "what's": "what is", "let's": "let us", "he's": "he is",
    "she's": "she is", "i've": "i have", "we've": "we have", "you've": "you have", "they've": "they have",
    "i'll": "i will", "you'll": "you will", "we'll": "we will", "they'll": "they will", "he'll": "he will",
    "i'd": "i would", "you'd": "you would", "don't": "do not", "doesn't": "does not", "didn't": "did not",
    "can't": "can not", "cannot": "can not", "won't": "will not", "isn't": "is not", "aren't": "are not",
    "wasn't": "was not", "weren't": "were not", "haven't": "have not", "hasn't": "has not",
    "wouldn't": "would not", "couldn't": "could not", "shouldn't": "should not",
}
FILLERS = {"um", "uh", "er", "erm", "hmm", "ah", "uhm", "mm", "hm"}


def _num(m):
    s = m.group(0).replace(",", "")
    try:
        if re.fullmatch(r"\d+(st|nd|rd|th)", s):
            return " " + num2words(int(s[:-2]), to="ordinal") + " "
        if "." in s:
            return " " + num2words(float(s)) + " "
        n = int(s)
        if 1100 <= n <= 1999 and len(s) == 4:
            return " " + num2words(n, to="year") + " "
        return " " + num2words(n) + " "
    except Exception:
        return " " + s + " "


def _common(s):
    s = unicodedata.normalize("NFKC", s).lower()
    s = s.replace("&", " and ").replace("%", " percent ")
    s = re.sub(r"[$]\s?(\d[\d,]*(?:\.\d+)?)", r"\1 dollars", s)
    s = re.sub(r"£\s?(\d[\d,]*(?:\.\d+)?)", r"\1 pounds", s)
    s = re.sub(r"₹\s?(\d[\d,]*(?:\.\d+)?)", r"\1 rupees", s)
    s = re.sub(r"\d[\d,]*(?:\.\d+)?(?:st|nd|rd|th)?", _num, s)
    s = s.replace("-", " ").replace("—", " ").replace("–", " ").replace("/", " ")
    s = s.replace("’", "'")
    s = re.sub(r"[a-z]+'[a-z]+", lambda m: CONTRACTIONS.get(m.group(0), m.group(0)), s)
    s = re.sub(r"['`]", "", s)
    s = re.sub(r"[^\w\s]", " ", s)
    return s.split()


def normalise_en(s):
    out = []
    for w in _common(s):
        w = ABBR.get(w, w)
        w = UK_US.get(w, w)
        if w in FILLERS:
            continue
        out.extend(w.split())
    return " ".join(out)


# --- Devanagari -> casual Roman ---------------------------------------------------------------
CONS = {
    "क": "k", "ख": "kh", "ग": "g", "घ": "gh", "ङ": "n", "च": "ch", "छ": "chh", "ज": "j", "झ": "jh", "ञ": "n",
    "ट": "t", "ठ": "th", "ड": "d", "ढ": "dh", "ण": "n", "त": "t", "थ": "th", "द": "d", "ध": "dh", "न": "n",
    "प": "p", "फ": "ph", "ब": "b", "भ": "bh", "म": "m", "य": "y", "र": "r", "ल": "l", "व": "v", "श": "sh",
    "ष": "sh", "स": "s", "ह": "h", "ळ": "l", "क़": "q", "ख़": "kh", "ग़": "g", "ज़": "z", "ड़": "d", "ढ़": "rh",
    "फ़": "f", "य़": "y",
}
VOW = {"अ": "a", "आ": "aa", "इ": "i", "ई": "i", "उ": "u", "ऊ": "oo", "ऋ": "ri", "ए": "e", "ऐ": "ai",
       "ओ": "o", "औ": "au", "ऑ": "o", "ऍ": "e", "ऎ": "e", "ऒ": "o"}
MATRA = {"ा": "a", "ि": "i", "ी": "i", "ु": "u", "ू": "oo", "ृ": "ri", "े": "e", "ै": "ai", "ो": "o",
         "ौ": "au", "ॉ": "o", "ॅ": "e", "ॆ": "e", "ॊ": "o"}
NUKTA, VIRAMA = "़", "्"
NASAL = {"ं": "n", "ँ": "n", "ः": "h"}
DIGITS = str.maketrans("०१२३४५६७८९", "0123456789")


def romanise(word):
    """One Devanagari word -> casual Roman spelling. Latin text passes through unchanged.

    Schwa deletion: the inherent "a" of a consonant is dropped at the end of a word and in the
    context vowel+C_C+vowel ("आपका" -> "aapka", "अपने" -> "apne"), the usual Hindi rule.
    """
    word = unicodedata.normalize("NFC", word).translate(DIGITS)
    toks, i, n = [], 0, len(word)  # (text, kind) kind: C consonant, S inherent schwa, V vowel, O other
    while i < n:
        ch = word[i]
        if i + 1 < n and word[i + 1] == NUKTA:
            ch = unicodedata.normalize("NFC", ch + NUKTA)
            if ch not in CONS:  # NFC has no single code point for some nukta letters
                ch = word[i]
            i += 1
        if ch in CONS:
            toks.append((CONS[ch], "C"))
            nxt = word[i + 1] if i + 1 < n else ""
            if nxt in MATRA:
                toks.append((MATRA[nxt], "V")); i += 2; continue
            if nxt == VIRAMA:
                i += 2; continue
            toks.append(("a", "S"))
            i += 1; continue
        if ch in VOW:
            toks.append((VOW[ch], "V"))
        elif ch in MATRA:
            toks.append((MATRA[ch], "V"))
        elif ch in NASAL:
            toks.append((NASAL[ch], "O"))
        elif ch in ("\u200c", "\u200d", NUKTA, VIRAMA):
            pass
        else:
            toks.append((ch, "O"))
        i += 1
    kinds = [k for _, k in toks]
    keep = [True] * len(toks)
    for j, (t, k) in enumerate(toks):
        if k != "S":
            continue
        rest = [x for x in kinds[j + 1:] if x != "O"]
        if not rest:  # word-final (possibly before a nasal mark)
            keep[j] = False
            continue
        prev_vowel = j >= 2 and kinds[j - 2] in ("V", "S") and keep[j - 2]
        if prev_vowel and kinds[j + 1:j + 3] in (["C", "V"], ["C", "S"]) and j + 2 < len(toks) \
                and any(x in ("V", "S") for x in kinds[j + 3:j + 4]) is False and kinds[j + 2] == "V":
            keep[j] = False
        elif prev_vowel and kinds[j + 1:j + 3] == ["C", "S"] and any(x != "O" for x in kinds[j + 3:]):
            keep[j] = False
    return "".join(t for (t, _), kp in zip(toks, keep) if kp)


DEVANAGARI = re.compile(r"[ऀ-ॿ]")


def has_devanagari(s):
    return bool(DEVANAGARI.search(s))


def normalise_hinglish(s):
    s = unicodedata.normalize("NFC", s).replace("।", " ").replace("॥", " ")
    words = [romanise(w) if has_devanagari(w) else w for w in s.split()]
    out = [w for w in _common(" ".join(words)) if w not in FILLERS]
    return " ".join(out)


def loose_key(word):
    w = word.lower()
    for a, b in (("aa", "a"), ("ee", "i"), ("ii", "i"), ("oo", "u"), ("uu", "u"), ("ou", "o"), ("au", "o"),
                 ("ai", "e"), ("ae", "e"), ("ei", "e"), ("w", "v"), ("z", "j"), ("ph", "f"), ("q", "k"),
                 ("x", "ks"), ("y", "i"), ("c", "k")):
        w = w.replace(a, b)
    w = re.sub(r"([kgjtdpbsr])h", r"\1", w)  # aspirates / sh / ch -> base consonant
    w = re.sub(r"(.)\1+", r"\1", w)  # doubled letters
    w = re.sub(r"h$", "", w)
    w = re.sub(r"n(?=[kgjtdpb])", "", w)  # nasal before stop (mein/me, hain/hai handled below)
    w = re.sub(r"n$", "", w) if len(w) > 2 else w
    return w
