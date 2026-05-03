"""
Two-layer NLP engine for MindCheck.

Layer 1 — Weighted keyword rules with negation + intensifier detection.
Layer 2 — VADER sentiment (NLTK) for compound polarity adjustment.
"""

import re
from dataclasses import dataclass
from typing import Dict, List, Tuple

# ─── Keyword dictionaries  (weight scale: negative = lowers risk, positive = raises risk) ───

CRISIS: Dict[str, float] = {
    "suicide": 10, "suicidal": 10, "kill myself": 10, "end my life": 10,
    "want to die": 10, "can't go on": 9, "end it all": 9,
    "better off dead": 10, "no reason to live": 10, "not worth living": 9,
    "hurt myself": 8, "self harm": 9, "self-harm": 9, "cutting myself": 9,
    "overdose": 9,
}

SUBSTANCE: Dict[str, float] = {
    "relapse": 8, "withdrawal": 8, "cravings": 7, "binge": 7,
    "blackout": 8, "wasted": 7, "high on": 6, "getting high": 7,
    "pills": 5, "cocaine": 9, "meth": 10, "heroin": 10,
    "drinking more": 6, "drink to cope": 8, "drink when stressed": 7,
    "can't stop drinking": 8, "drunk every": 8,
    "alcohol": 4, "drinking": 4, "drunk": 5, "wine": 3, "beer": 3,
    "weed": 3, "marijuana": 3, "drugs": 7, "using": 4,
}

DISTRESS: Dict[str, float] = {
    "hopeless": 9, "worthless": 9, "empty inside": 8, "empty": 7,
    "numb": 7, "going numb": 8,
    "severe depression": 10, "depressed": 8, "depression": 7,
    "panic attack": 8, "panic": 6, "anxiety attack": 8,
    "anxious": 5, "anxiety": 5, "overwhelmed": 6,
    "terrified": 7, "paranoid": 7,
    "can't cope": 8, "breaking down": 8, "losing my mind": 8,
    "mental breakdown": 9,
    "stressed": 4, "stress": 3, "worried": 4, "scared": 4,
    "crying": 4, "tearful": 4, "miserable": 6, "sad": 3,
    "lonely": 5, "isolated": 6, "withdrawn": 5, "disconnected": 5,
    "exhausted": 5, "drained": 5, "burnout": 6, "burned out": 6,
    "can't sleep": 6, "insomnia": 6, "nightmares": 5,
    "no motivation": 6, "apathetic": 6, "unmotivated": 5,
    "feeling heavy": 5, "dark thoughts": 7, "dark place": 6,
}

PHYSICAL: Dict[str, float] = {
    "chest pain": 7, "racing heart": 6, "heart racing": 6,
    "shaking": 5, "trembling": 5, "hyperventilating": 7,
    "can't eat": 4, "not eating": 4, "no appetite": 4,
}

POSITIVE: Dict[str, float] = {
    "amazing": -5, "fantastic": -5, "wonderful": -4, "great": -4,
    "happy": -4, "joyful": -4, "grateful": -4, "thankful": -3,
    "hopeful": -4, "optimistic": -4, "motivated": -4, "energized": -4,
    "good": -2, "okay": -1, "alright": -1, "fine": -1,
    "better": -2, "improving": -3, "recovering": -3,
    "calm": -3, "peaceful": -3, "relaxed": -3, "content": -3,
    "sober": -4, "clean": -2, "strong": -3,
}

ALL_KEYWORDS = {**CRISIS, **SUBSTANCE, **DISTRESS, **PHYSICAL, **POSITIVE}

NEGATIONS = frozenset({
    "not", "n't", "never", "no", "without", "barely", "hardly",
    "don't", "doesn't", "didn't", "won't", "wasn't", "isn't", "haven't",
})
INTENSIFIERS = frozenset({
    "very", "really", "extremely", "so", "incredibly", "absolutely",
    "quite", "totally", "deeply", "severely", "super", "terribly",
})

# ─── Output dataclass ───

@dataclass
class NLPResult:
    total_score: float      # 0-100
    band: str               # Low / Moderate / High
    confidence: float       # 0.0 – 1.0
    flagged_keywords: list  # top flagged terms
    sentiment: str          # positive / neutral / negative
    emotion: str            # calm / mild_distress / anxious / depressed / at_risk / crisis
    message: str
    tip: str
    has_crisis_flag: bool


# ─── VADER (lazy-loaded) ───

_vader = None


def _get_vader_compound(text: str) -> float:
    global _vader
    if _vader is None:
        try:
            import nltk
            from nltk.sentiment.vader import SentimentIntensityAnalyzer
            try:
                _vader = SentimentIntensityAnalyzer()
            except LookupError:
                nltk.download("vader_lexicon", quiet=True)
                _vader = SentimentIntensityAnalyzer()
        except ImportError:
            return 0.0
    if _vader is None:
        return 0.0
    return _vader.polarity_scores(text)["compound"]


# ─── Core analysis ───

def _tokenize(text: str) -> List[str]:
    return re.findall(r"\b\w+\b|n't", text.lower())


def _has_negation(words: List[str], start: int) -> bool:
    return any(w in NEGATIONS for w in words[max(0, start - 3): start])


def _intensifier_mult(words: List[str], start: int) -> float:
    return 1.5 if any(w in INTENSIFIERS for w in words[max(0, start - 2): start]) else 1.0


def _score_text(text: str) -> Tuple[float, List[str]]:
    """Return (raw_score, flagged_keywords) for a single answer string."""
    if not text or not text.strip():
        return 10.0, []

    words = _tokenize(text)
    raw = 10.0  # neutral baseline
    flagged: List[str] = []
    used_spans: set = set()

    # Sort keywords longest-first so "drink to cope" wins over "drink"
    for kw, weight in sorted(ALL_KEYWORDS.items(), key=lambda x: -len(x[0].split())):
        kw_words = kw.split()
        kw_len = len(kw_words)

        for i in range(len(words) - kw_len + 1):
            if words[i: i + kw_len] != kw_words:
                continue
            span = frozenset(range(i, i + kw_len))
            if span & used_spans:
                continue  # already matched a longer phrase

            adjusted = (
                -weight * 0.5 if _has_negation(words, i)
                else weight * _intensifier_mult(words, i)
            )
            raw += adjusted
            if abs(adjusted) >= 2 and kw not in flagged:
                flagged.append(kw)
            used_spans |= span

    # VADER adjustment: negative polarity → higher risk
    compound = _get_vader_compound(text)
    raw += compound * -15  # compound = -1 → +15 risk; compound = +1 → -15 risk

    return raw, flagged


def analyze_answers(answers: Dict[str, str]) -> NLPResult:
    """
    Analyse a dict of {question_text: free-text answer} and return NLPResult.
    """
    if not answers:
        return NLPResult(
            total_score=10.0, band="Low", confidence=0.3,
            flagged_keywords=[], sentiment="neutral", emotion="calm",
            message="Keep checking in every day.",
            tip="Try to be expressive next time for a more personalised insight.",
            has_crisis_flag=False,
        )

    per_scores: List[float] = []
    all_flagged: List[str] = []
    has_crisis = False

    for question, answer in answers.items():
        score, flagged = _score_text(answer)
        per_scores.append(score)
        for kw in flagged:
            if kw not in all_flagged:
                all_flagged.append(kw)
        if any(ck in answer.lower() for ck in CRISIS):
            has_crisis = True

    # Aggregate: 60% max answer score + 40% mean (worst answer dominates)
    max_s = max(per_scores)
    mean_s = sum(per_scores) / len(per_scores)
    agg = max_s * 0.6 + mean_s * 0.4

    # Normalise raw (-35 → 0, 10 → 33, 80 → 100)
    #   raw range approximately: -35 (all very positive) to +80 (extreme distress)
    normalised = max(0.0, min(100.0, (agg + 35) / 115 * 100))

    if has_crisis:
        normalised = max(normalised, 85.0)

    # Band
    if normalised <= 40:
        band = "Low"
    elif normalised <= 65:
        band = "Moderate"
    else:
        band = "High"

    # Confidence: keyword density + crisis certainty
    total_words = sum(len(a.split()) for a in answers.values()) or 1
    density = len(all_flagged) / total_words
    confidence = min(0.96, 0.38 + density * 10 + (0.15 if has_crisis else 0))

    # Sentiment via VADER on combined text
    combined = " ".join(answers.values())
    compound = _get_vader_compound(combined)
    if compound > 0.2:
        sentiment = "positive"
    elif compound < -0.2:
        sentiment = "negative"
    else:
        sentiment = "neutral"

    # Emotion label
    if has_crisis:
        emotion = "crisis"
    elif normalised > 75:
        emotion = "at_risk"
    elif normalised > 55:
        emotion = "depressed"
    elif normalised > 40:
        emotion = "anxious"
    elif normalised > 25:
        emotion = "mild_distress"
    else:
        emotion = "calm"

    # Message + tip
    if has_crisis:
        message = "We noticed some very concerning phrases in your responses. Please reach out immediately."
        tip = "Call a crisis helpline or go to your nearest emergency services now. You matter."
    elif band == "High":
        message = "Your responses suggest significant distress. That took courage to share."
        tip = "Please talk to a counsellor, trusted person, or healthcare provider today."
    elif band == "Moderate":
        message = "You're carrying some weight right now. Acknowledging it is the first step."
        tip = "Try small daily self-care habits — a walk, journaling, or one honest conversation."
    else:
        message = "You seem to be in a relatively good place. Keep nurturing that."
        tip = "Maintain your healthy habits and keep checking in daily to track your wellbeing."

    return NLPResult(
        total_score=round(normalised, 1),
        band=band,
        confidence=round(confidence, 2),
        flagged_keywords=all_flagged[:10],
        sentiment=sentiment,
        emotion=emotion,
        message=message,
        tip=tip,
        has_crisis_flag=has_crisis,
    )
