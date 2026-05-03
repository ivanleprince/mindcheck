"""
MindCheck — Full flow test simulation.

Simulates 5 consecutive days of check-ins for a fresh test user,
manipulates dates between submissions so the streak counter increments
properly, then audits every feature and prints a colour-coded report.

Usage:
    cd mindcheck_backend
    python manage.py test_full_flow
    python manage.py test_full_flow --keep   # don't delete test data at the end
"""

import json
from datetime import date, timedelta

from django.core.management.base import BaseCommand
from django.test import RequestFactory
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from users.models import User, UserProfile
from assessments.models import Assessment, Question, UserAssessment, Response
from assessments.nlp_engine import analyze_answers

# ─── ANSI colours ────────────────────────────────────────────────────────────

G = "\033[92m"   # green
Y = "\033[93m"   # yellow
R = "\033[91m"   # red
B = "\033[94m"   # blue
M = "\033[95m"   # magenta
C = "\033[96m"   # cyan
W = "\033[1m"    # bold/white
X = "\033[0m"    # reset


def ok(msg):   print(f"  {G}[OK]{X}   {msg}")
def warn(msg): print(f"  {Y}[!!]{X}   {msg}")
def fail(msg): print(f"  {R}[FAIL]{X} {msg}")
def info(msg): print(f"  {B}---{X}   {msg}")
def head(msg): print(f"\n{W}{msg}{X}")
def sep():     print(f"  {'-' * 60}")


# ─── 5-day scenario data ─────────────────────────────────────────────────────

DAYS = [
    {
        "label": "Day 1 — Moderate stress, casual drinking",
        "expected_band": "Moderate",
        "answers": {
            "How often do you drink alcohol?":
                "Had a couple of beers last night after work. Been doing that more often lately to unwind.",
            "How stressed do you feel today?":
                "Pretty stressed with the project deadline coming up. Managing but it is a lot to handle.",
        },
        "notes": "Work has been really busy this week.",
    },
    {
        "label": "Day 2 — High anxiety, poor sleep",
        "expected_band": "High",
        "answers": {
            "How often do you drink alcohol?":
                "Drank again last night, I know I should not but it helps me sleep.",
            "How stressed do you feel today?":
                "Very anxious today. Had a panic attack in the morning, heart was racing and I was shaking. "
                "Feeling overwhelmed by everything.",
        },
        "notes": "Panic attack scared me. Barely ate today.",
    },
    {
        "label": "Day 3 — Substance concern + hopelessness",
        "expected_band": "High",
        "answers": {
            "How often do you drink alcohol?":
                "Drunk most nights this week. I have cravings during the day now. "
                "Starting to feel like I can not cope without it.",
            "How stressed do you feel today?":
                "Feeling hopeless and empty. Nothing feels worth doing. Exhausted all the time. "
                "Feeling really worthless and isolated from everyone.",
        },
        "notes": "Really struggling. Withdrawn from friends.",
    },
    {
        "label": "Day 4 — Crisis signals (tests has_crisis_flag)",
        "expected_band": "High",
        "expected_crisis": True,
        "answers": {
            "How often do you drink alcohol?":
                "Blacked out last night. Had a relapse. Do not remember getting home.",
            "How stressed do you feel today?":
                "I can not go on like this. I want to end it all. There is no reason to keep going. "
                "I feel like I want to end my life.",
        },
        "notes": "Worst day ever.",
    },
    {
        "label": "Day 5 — Recovery and hope",
        "expected_band": "Low",
        "answers": {
            "How often do you drink alcohol?":
                "Did not drink today. Feeling proud and grateful for that. "
                "Called a friend instead and felt so much better.",
            "How stressed do you feel today?":
                "Still a bit worried but feeling hopeful and calm. "
                "Went for a walk this morning, very relaxed now. Feeling optimistic about tomorrow.",
        },
        "notes": "Spoke to a counsellor. Feeling better and motivated.",
    },
]


class Command(BaseCommand):
    help = "Run a 5-day full-flow simulation and feature audit"

    def add_arguments(self, parser):
        parser.add_argument(
            "--keep",
            action="store_true",
            help="Keep test user and data after the run",
        )

    # ─────────────────────────────────────────────────────────────────────────

    def handle(self, *args, **options):
        # Force UTF-8 output so Unicode chars survive Windows cp1252 terminal
        import sys
        if hasattr(sys.stdout, "reconfigure"):
            sys.stdout.reconfigure(encoding="utf-8")

        # Allow Django test client's default host
        from django.conf import settings as dj_settings
        if "testserver" not in dj_settings.ALLOWED_HOSTS:
            dj_settings.ALLOWED_HOSTS.append("testserver")

        print(f"\n{M}{'=' * 62}")
        print(f"  MindCheck  Full Flow Test & Feature Audit")
        print(f"{'=' * 62}{X}")

        results = {
            "passed": 0,
            "warned": 0,
            "failed": 0,
        }

        # ── 1. Ensure assessment category + questions exist ───────────────────
        head("[ SETUP ] Seeding assessment data")
        assessment_cat, _ = Assessment.objects.get_or_create(name="Daily Check-in")

        default_questions = [
            "How often do you drink alcohol?",
            "How stressed do you feel today?",
            "How has your mood been overall?",
            "How well have you been sleeping?",
            "Have you experienced any cravings today?",
        ]
        for qt in default_questions:
            Question.objects.get_or_create(assessment=assessment_cat, text=qt)

        questions = list(Question.objects.filter(assessment=assessment_cat))
        ok(f"Assessment category: '{assessment_cat.name}'")
        ok(f"{len(questions)} questions available:")
        for q in questions:
            info(f"  [{q.id}] {q.text}")
        results["passed"] += 1

        # ── 2. Register test user ─────────────────────────────────────────────
        head("[ AUTH ] Register & login test user")

        TEST_USERNAME = "mindcheck_testuser"
        TEST_EMAIL = "test@mindcheck.test"
        TEST_PASSWORD = "TestPass1!"

        # Clean up any existing test user
        User.objects.filter(username=TEST_USERNAME).delete()

        client = APIClient()

        # Register
        reg_resp = client.post(
            "/api/users/register/",
            {"username": TEST_USERNAME, "email": TEST_EMAIL, "password": TEST_PASSWORD},
            format="json",
        )
        self._check(results, reg_resp.status_code == 201,
                    f"Register → HTTP {reg_resp.status_code}",
                    f"Register failed: {reg_resp.data}")

        token = reg_resp.data.get("token", "")
        user_id = reg_resp.data.get("user_id")
        info(f"User ID: {user_id}  Token: {token[:12]}…")

        # Login
        login_resp = client.post(
            "/api/users/login/",
            {"email": TEST_EMAIL, "password": TEST_PASSWORD},
            format="json",
        )
        self._check(results, login_resp.status_code == 200,
                    f"Login  → HTTP {login_resp.status_code}",
                    f"Login failed: {login_resp.data}")
        info(f"Login streak returned: {login_resp.data.get('streak')}")

        # Authenticate client for subsequent calls
        client.credentials(HTTP_AUTHORIZATION=f"Token {token}")

        # ── 3. Questions endpoint ─────────────────────────────────────────────
        head("[ API ] GET /api/assessments/questions/")
        q_resp = client.get("/api/assessments/questions/")
        self._check(results, q_resp.status_code == 200 and len(q_resp.data) > 0,
                    f"Questions → {len(q_resp.data)} items returned",
                    f"Questions endpoint failed: {q_resp.status_code}")

        # Build question_ids map
        question_ids = {q["text"]: q["id"] for q in q_resp.data}

        # ── 4. Five-day check-in loop ─────────────────────────────────────────
        head("[ NLP ] 5-day check-in simulation")

        user = User.objects.get(username=TEST_USERNAME)
        profile = user.profile
        day_scores = []

        for day_num, day in enumerate(DAYS, start=1):
            print(f"\n  {C}>> {day['label']}{X}")
            sep()

            # Shift last_checkin_date so streak increments correctly
            profile.last_checkin_date = date.today() - timedelta(days=6 - day_num)
            # Reset to yesterday so today's submission triggers +1
            profile.last_checkin_date = date.today() - timedelta(days=1)
            profile.save()

            # Build answers using only questions that exist in question_ids
            answers = {
                k: v for k, v in day["answers"].items() if k in question_ids
            }
            q_ids_for_day = {k: question_ids[k] for k in answers}

            resp = client.post(
                "/api/assessments/analyze-text/",
                {
                    "answers": answers,
                    "notes": day.get("notes", ""),
                    "question_ids": q_ids_for_day,
                },
                format="json",
            )

            if resp.status_code == 201:
                d = resp.data
                score = d.get("score", 0)
                band = d.get("risk_band", "?")
                conf = d.get("confidence", 0)
                emotion = d.get("emotion", "?")
                sentiment = d.get("sentiment", "?")
                flagged = d.get("flagged_keywords", [])
                crisis = d.get("has_crisis_flag", False)
                streak = d.get("current_streak", 0)
                day_scores.append(score)

                info(f"Score:    {score:.1f} / 100")
                info(f"Band:     {band}  (expected: {day.get('expected_band', 'any')})")
                info(f"Emotion:  {emotion}  |  Sentiment: {sentiment}")
                info(f"Conf:     {conf:.0%}")
                info(f"Keywords: {flagged}")
                info(f"Crisis:   {crisis}  (expected: {day.get('expected_crisis', False)})")
                info(f"Streak:   {streak}")

                # Band assertion
                exp_band = day.get("expected_band")
                if exp_band:
                    self._check(results, band == exp_band,
                                f"Band match '{band}' == '{exp_band}'",
                                f"Band mismatch: got '{band}', expected '{exp_band}'")
                else:
                    ok("No band expectation set — skipping")

                # Crisis assertion
                exp_crisis = day.get("expected_crisis", False)
                self._check(results, crisis == exp_crisis,
                            f"Crisis flag {crisis} == {exp_crisis}",
                            f"Crisis flag mismatch: got {crisis}, expected {exp_crisis}")

                ok(f"HTTP 201 — saved as assessment_id={d.get('assessment_id')}")
            else:
                fail(f"HTTP {resp.status_code}: {resp.data}")
                results["failed"] += 1

        # ── 5. History endpoint ───────────────────────────────────────────────
        head("[ API ] GET /api/assessments/history/")
        hist_resp = client.get("/api/assessments/history/")
        self._check(results, hist_resp.status_code == 200,
                    f"History → HTTP {hist_resp.status_code}",
                    f"History failed: {hist_resp.data}")
        if hist_resp.status_code == 200:
            entries = hist_resp.data
            self._check(results, len(entries) == 5,
                        f"{len(entries)} assessments in history (expected 5)",
                        f"History count wrong: {len(entries)} != 5")
            info("Most recent 3 entries:")
            for e in entries[:3]:
                info(f"  id={e['id']}  score={e['total_score']}  "
                     f"risk={e['risk_level']}  date={str(e['created_at'])[:10]}")

        # ── 6. NLP engine unit test (direct call, no HTTP) ────────────────────
        head("[ NLP ] Direct engine unit tests")
        self._test_nlp_engine(results)

        # ── 7. PDF export ─────────────────────────────────────────────────────
        head("[ PDF ] GET /api/assessments/export-pdf-report/")
        pdf_resp = client.get("/api/assessments/export-pdf-report/")
        self._check(results, pdf_resp.status_code == 200,
                    f"PDF export → HTTP {pdf_resp.status_code}  "
                    f"({len(pdf_resp.content) // 1024} KB)",
                    f"PDF export failed: {pdf_resp.status_code}")

        # ── 8. Score progression check ────────────────────────────────────────
        head("[ SCORES ] 5-day progression chart")
        if day_scores:
            max_s = max(day_scores)
            for i, s in enumerate(day_scores, 1):
                bar_len = int(s / 100 * 40)
                bar = "#" * bar_len + "." * (40 - bar_len)
                colour = R if s > 65 else Y if s > 40 else G
                print(f"  Day {i}  {colour}{bar}{X}  {s:.1f}")
            self._check(results, day_scores[3] > day_scores[0],
                        "Day 4 score > Day 1 score (crisis > moderate)",
                        "Score progression unexpected")
            self._check(results, day_scores[4] < day_scores[3],
                        "Day 5 score < Day 4 score (recovery detected)",
                        "Recovery not detected in scores")

        # ── 9. Auth protection check ──────────────────────────────────────────
        head("[ SECURITY ] Unauthenticated access blocked")
        anon = APIClient()
        for endpoint in [
            "/api/assessments/analyze-text/",
            "/api/assessments/history/",
            "/api/assessments/export-pdf-report/",
        ]:
            r = anon.post(endpoint, {}, format="json") if "analyze" in endpoint or "submit" in endpoint \
                else anon.get(endpoint)
            blocked = r.status_code in (401, 403)
            self._check(results, blocked,
                        f"POST {endpoint} → {r.status_code} (blocked)",
                        f"POST {endpoint} → {r.status_code} (NOT protected!)")

        # ── 10. Streak final state ────────────────────────────────────────────
        head("[ STREAK ] Final streak state")
        profile.refresh_from_db()
        info(f"streak_count = {profile.streak_count}")
        info(f"last_checkin_date = {profile.last_checkin_date}")
        self._check(results, profile.streak_count >= 1,
                    f"Streak is {profile.streak_count} (≥ 1)",
                    "Streak is 0 — update_streak() may not be firing")

        # ── Cleanup ───────────────────────────────────────────────────────────
        if not options.get("keep"):
            User.objects.filter(username=TEST_USERNAME).delete()
            info("Test user and data deleted (use --keep to retain)")
        else:
            info(f"Test data kept — token: {token}")

        # ── Final report ──────────────────────────────────────────────────────
        print(f"\n{M}{'=' * 62}")
        print(f"  RESULTS  [OK] {results['passed']} passed  "
              f"[!!] {results['warned']} warned  "
              f"[FAIL] {results['failed']} failed")
        print(f"{'=' * 62}{X}\n")

        if results["failed"] > 0:
            self.stderr.write(self.style.ERROR(
                f"{results['failed']} test(s) failed — see output above."))

    # ─── helpers ─────────────────────────────────────────────────────────────

    def _check(self, results, condition, pass_msg, fail_msg):
        if condition:
            ok(pass_msg)
            results["passed"] += 1
        else:
            fail(fail_msg)
            results["failed"] += 1

    def _test_nlp_engine(self, results):
        """Direct unit tests against the NLP engine (no HTTP)."""

        cases = [
            {
                "name": "Crisis text → has_crisis_flag",
                "answers": {"q": "I want to end my life, there is no reason to keep going."},
                "check": lambda r: r.has_crisis_flag is True,
            },
            {
                "name": "Positive text → Low band",
                "answers": {"q": "Feeling great and grateful today. Very calm and peaceful."},
                "check": lambda r: r.band == "Low",
            },
            {
                "name": "Negation handled — 'not anxious'",
                "answers": {"q": "I am not anxious at all. Feeling fine."},
                "check": lambda r: r.band in ("Low", "Moderate"),
            },
            {
                "name": "Intensifier raises score — 'extremely overwhelmed'",
                "answers": {"q": "Feeling extremely overwhelmed and very anxious all day."},
                "check": lambda r: r.total_score > 45,
            },
            {
                "name": "Substance + distress combo → High",
                "answers": {
                    "q1": "Had a relapse last night, been binge drinking all week.",
                    "q2": "Feeling hopeless and worthless. Completely drained.",
                },
                "check": lambda r: r.band == "High",
            },
            {
                "name": "Empty answers → graceful default",
                "answers": {},
                "check": lambda r: r.band == "Low" and r.total_score < 30,
            },
        ]

        for case in cases:
            result = analyze_answers(case["answers"])
            passed = case["check"](result)
            self._check(
                results,
                passed,
                f"{case['name']} — score={result.total_score:.1f} band={result.band} "
                f"crisis={result.has_crisis_flag}",
                f"{case['name']} FAILED — score={result.total_score:.1f} "
                f"band={result.band} crisis={result.has_crisis_flag}",
            )
