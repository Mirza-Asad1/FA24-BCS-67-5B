"""Generate the FixMate service-request dataset.

IMPORTANT: this dataset is SYNTHETIC. No real customer data exists for
FixMate yet. Every row is produced by this seeded script from hand-written
problem phrases (English and Roman Urdu, Pakistan context) combined with
greetings, locations, urgency/cost tails, casing changes and small typos.

Labels are the exact FixMate category IDs from
lib/core/constants/service_categories.dart (enum ServiceCategoryId):
electrician, plumber, acTechnician, carpenter.

Run:  python data/generate_dataset.py
Out:  data/fixmate_service_requests.csv
"""

from __future__ import annotations

import csv
import random
from pathlib import Path

SEED = 42
ROWS_PER_CLASS = 300
OUT = Path(__file__).resolve().parent / "fixmate_service_requests.csv"

PHRASES: dict[str, dict[str, list[str]]] = {
    "electrician": {
        "en": [
            "light is not turning on", "the fan is not working",
            "ceiling fan is making noise and running slow",
            "switch board is sparking", "socket is giving electric shock",
            "breaker keeps tripping", "MCB trips again and again",
            "there was a short circuit", "burning smell from the wires",
            "need complete new wiring", "want to install a ceiling fan",
            "need new lights installed", "tube light keeps flickering",
            "power goes off in only one room", "UPS wiring needs checking",
            "voltage is fluctuating", "doorbell is not working",
            "need to replace a broken switch", "earthing problem in the house",
            "inverter connection is not working", "DB box has a burning smell",
            "extension board melted", "need a chandelier installed",
            "exhaust fan motor is not running", "fuse has blown",
            "electric meter wire is loose", "getting a shock from the fridge body",
            "half the house has no electricity", "plug point is loose and hot",
            "LED panel light stopped working",
        ],
        "ur": [
            "light nahi jal rahi", "pankha nahi chal raha",
            "pankha awaz kar raha hai aur ahista chal raha hai",
            "switch board se chingari nikal rahi hai",
            "socket mein current aa raha hai",
            "breaker baar baar trip ho raha hai", "wiring jal gayi hai",
            "sirf ek kamre ki bijli chali jati hai",
            "naya pankha lagwana hai", "tube light jal bujh rahi hai",
            "short circuit ho gaya hai", "UPS ki wiring check karwani hai",
            "voltage upar neeche ho raha hai", "ghanti kharab ho gayi hai",
            "board se jalne ki boo aa rahi hai", "fuse ur gaya hai",
            "earthing ka masla hai", "bijli ka meter wala taar dheela hai",
            "plug garam ho jata hai", "aadhay ghar ki light gayi hui hai",
        ],
    },
    "plumber": {
        "en": [
            "water is leaking from the pipe", "the tap keeps dripping",
            "kitchen sink is blocked", "drain is clogged",
            "toilet flush is not working", "commode is leaking at the base",
            "geyser is not heating water", "geyser is leaking",
            "water tank is overflowing", "water motor is not pumping water",
            "very low water pressure in the shower",
            "bathroom floor drain is blocked", "a pipe has burst",
            "need a new tap installed", "washbasin is leaking underneath",
            "sewerage line is choked", "water is seeping through the wall",
            "shower head is broken", "hot water line is leaking",
            "gas geyser pilot is not igniting", "flush tank keeps running",
            "bad smell coming from the drain", "no water coming in the taps",
            "water meter connection is leaking", "need to fix a leaking valve",
            "bathtub drain is slow", "rooftop tank pipe is broken",
        ],
        "ur": [
            "pipe se pani tapak raha hai", "nalka band nahi ho raha",
            "sink band ho gaya hai", "gutter band hai",
            "flush kaam nahi kar raha", "geyser garam pani nahi de raha",
            "geyser leak kar raha hai", "tanki overflow ho rahi hai",
            "motor pani nahi utha rahi", "shower mein pani ka pressure kam hai",
            "pipe phat gaya hai", "naya nalka lagwana hai",
            "deewar mein seelan aa rahi hai", "naali se badboo aa rahi hai",
            "commode se pani leak ho raha hai", "nalkon mein pani nahi aa raha",
            "washbasin ke neeche se pani nikal raha hai",
            "tanki ka pipe toot gaya hai", "geyser ka pilot nahi jal raha",
        ],
    },
    "acTechnician": {
        "en": [
            "AC is not cooling", "AC is blowing warm air",
            "AC needs a gas refill", "water is dripping from the AC indoor unit",
            "AC outdoor unit is not starting", "need a split AC installed",
            "AC needs service and cleaning", "AC is making a loud noise",
            "AC is not responding to the remote",
            "inverter AC is showing an error code",
            "AC compressor is not starting", "AC switches off after a few minutes",
            "ice is forming on the AC pipes", "AC smells bad when turned on",
            "need to shift the AC to another room", "AC fan is not spinning",
            "window AC is not working", "AC filter needs cleaning",
            "AC capacitor needs replacement", "AC PCB card is damaged",
            "AC cooling is very weak", "AC is leaking gas",
        ],
        "ur": [
            "AC thanda nahi kar raha", "AC garam hawa de raha hai",
            "AC ki gas khatam ho gayi hai", "AC se pani tapak raha hai",
            "AC ka outdoor unit nahi chal raha", "AC lagwana hai",
            "AC ki service karwani hai", "AC bohat awaz kar raha hai",
            "AC error code show kar raha hai", "AC ka compressor start nahi ho raha",
            "AC ke pipe par barf jam gayi hai", "AC chalane par badboo aati hai",
            "AC doosre kamre mein shift karna hai", "AC ka filter saaf karwana hai",
            "AC ki cooling bohat kam hai", "AC thori dair baad band ho jata hai",
        ],
    },
    "carpenter": {
        "en": [
            "door is not closing properly", "door lock is broken",
            "door hinge is loose", "cabinet door fell off",
            "wardrobe sliding door is stuck", "drawer is stuck",
            "need to fix a broken chair", "bed frame is broken",
            "table leg is wobbly", "kitchen cabinets need repair",
            "wooden window frame is damaged", "termites damaged the wood",
            "need new shelves installed", "door makes a squeaking noise",
            "lock is jammed and the key will not turn",
            "need a new door handle", "sofa wooden frame is broken",
            "door swelled and got stuck after rain",
            "wooden floor plank is loose", "need a curtain rod installed",
            "want a custom bookshelf made", "main wooden gate is broken",
            "cupboard hinge came out", "dressing table mirror frame is loose",
        ],
        "ur": [
            "darwaza band nahi ho raha", "darwaze ka lock kharab hai",
            "kabza dheela ho gaya hai", "almari ka darwaza toot gaya",
            "daraz phans gaya hai", "kursi toot gayi hai",
            "bed ka frame toot gaya hai", "table hil rahi hai",
            "kitchen ki almariyan theek karwani hain",
            "lakri ki khirki kharab ho gayi hai", "deemak ne lakri kha li hai",
            "naye shelf lagwane hain", "darwaza awaz karta hai",
            "chabi lock mein phans gayi hai",
            "darwaze ka handle naya lagwana hai",
            "barish ke baad darwaza phool gaya hai",
            "sofay ka lakri wala frame toot gaya",
        ],
    },
}

# Deliberately harder rows: words from another trade appear, but the
# correct trade is clear to a human reader.
HARD: dict[str, list[str]] = {
    "electrician": [
        "socket near the kitchen sink is sparking",
        "water fell on the switch board and now there is no power",
        "the socket behind the AC is burnt",
        "bathroom exhaust fan is not working",
        "geyser room light switch is broken",
        "wardrobe light wiring is not working",
    ],
    "plumber": [
        "water leaking from the pipe near the electric meter",
        "water is dripping from the ceiling under the bathroom",
        "pipe under the kitchen cabinet is leaking",
        "AC drain water pipe on the roof is blocking the main drain",
        "washing machine water outlet pipe is leaking",
    ],
    "acTechnician": [
        "AC trips and switches off when compressor starts",
        "water from the AC is falling on the wall",
        "AC remote works but unit shows error and no cooling",
        "need to remove the AC before painting",
        "AC stand on the wall needs fixing and gas check",
    ],
    "carpenter": [
        "cabinet under the sink is rotten and the door fell off",
        "bathroom wooden door is swollen from water",
        "door frame near the switch board is broken",
        "wooden cover of the AC hole needs fixing",
        "kitchen drawer runner broke",
    ],
}

GREET_EN = ["", "", "Hello, ", "Hi, ", "Salam, ", "Please help, ", "Urgent: "]
GREET_UR = ["", "", "Assalam o alaikum, ", "Bhai, ", "Salam, ", "Sir, "]
LOC_EN = ["", "", " in the bedroom", " in the kitchen", " in the lounge",
          " in my office", " upstairs", " in the drawing room", " at my shop",
          " in the guest room"]
LOC_UR = ["", "", " bedroom mein", " kitchen mein", " lounge mein",
          " drawing room mein", " upar wale kamre mein", " dukaan mein"]
TAIL_EN = ["", "", ".", ". Please send someone today.", ". Need help urgently.",
           ". Can someone come tomorrow morning?", ". How much will it cost?",
           ". It started yesterday.", " since 2 days.", " please check."]
TAIL_UR = ["", "", ". Jaldi kisi ko bhej dein.", ". Aaj hi koi bhej dein.",
           ". Kal subah aa sakte hain?", ". Kitne paise lagenge?",
           ". Kal se masla hai.", " please jaldi.", " 2 din se."]


def typo(text: str, rng: random.Random) -> str:
    words = text.split()
    candidates = [i for i, w in enumerate(words) if len(w) > 4 and w.isalpha()]
    if not candidates:
        return text
    i = rng.choice(candidates)
    w = words[i]
    j = rng.randrange(1, len(w) - 1)
    if rng.random() < 0.5:
        w = w[:j] + w[j + 1:]  # drop a letter
    else:
        w = w[:j] + w[j + 1] + w[j] + w[j + 2:]  # swap two letters
    words[i] = w
    return " ".join(words)


def make_row(label: str, rng: random.Random) -> tuple[str, str]:
    roll = rng.random()
    if roll < 0.12:
        core, lang = rng.choice(HARD[label]), "en"
    else:
        lang = "en" if rng.random() < 0.55 else "ur"
        core = rng.choice(PHRASES[label][lang])
    # code-switching: Roman Urdu core with English tail and vice versa
    mixed = rng.random() < 0.2
    greet_pool = GREET_UR if (lang == "ur") != mixed else GREET_EN
    tail_pool = TAIL_UR if (lang == "ur") != mixed else TAIL_EN
    loc_pool = LOC_UR if lang == "ur" else LOC_EN
    text = f"{rng.choice(greet_pool)}{core}{rng.choice(loc_pool)}{rng.choice(tail_pool)}"
    if rng.random() < 0.15:
        text = typo(text, rng)
    r = rng.random()
    if r < 0.3:
        text = text.lower()
    elif r < 0.4:
        text = text[:1].upper() + text[1:]
    return " ".join(text.split()), ("mixed" if mixed else lang)


def main() -> None:
    rng = random.Random(SEED)
    rows: list[dict[str, str]] = []
    seen: set[str] = set()
    for label in PHRASES:
        count, attempts = 0, 0
        while count < ROWS_PER_CLASS:
            attempts += 1
            if attempts > ROWS_PER_CLASS * 200:
                raise RuntimeError(f"could not generate enough unique rows for {label}")
            text, lang = make_row(label, rng)
            key = text.lower().strip(" .")
            if key in seen:
                continue
            seen.add(key)
            rows.append({"text": text, "label": label, "language": lang, "source": "synthetic"})
            count += 1
    rng.shuffle(rows)
    with OUT.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=["text", "label", "language", "source"])
        writer.writeheader()
        writer.writerows(rows)
    print(f"wrote {len(rows)} rows to {OUT}")


if __name__ == "__main__":
    main()
