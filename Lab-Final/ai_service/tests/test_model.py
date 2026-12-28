"""Checks on the dataset, the split and the saved evaluation (no metric is asserted
to a hard-coded value: we only check consistency and that the model beats the baselines)."""

import json
import re
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DART_CATEGORIES = ROOT.parent / "lib" / "core" / "constants" / "service_categories.dart"
LABELS = ["electrician", "plumber", "acTechnician", "carpenter"]


def test_labels_match_flutter_enum():
    src = DART_CATEGORIES.read_text(encoding="utf-8")
    body = re.search(r"enum ServiceCategoryId \{([^}]*)\}", src).group(1)
    dart_ids = [s.strip() for s in body.split(",") if s.strip()]
    assert dart_ids == LABELS


def test_dataset_is_labelled_synthetic_and_balanced():
    df = pd.read_csv(ROOT / "data" / "fixmate_service_requests.csv")
    assert set(df["source"]) == {"synthetic"}
    assert set(df["label"]) == set(LABELS)
    counts = df["label"].value_counts()
    assert counts.min() == counts.max() == 300
    assert not df["text"].str.lower().duplicated().any()


def test_challenge_set_is_separate():
    ch = pd.read_csv(ROOT / "data" / "challenge_set.csv")
    df = pd.read_csv(ROOT / "data" / "fixmate_service_requests.csv")
    assert set(ch["source"]) == {"handwritten"}
    overlap = set(ch["text"].str.lower()) & set(df["text"].str.lower())
    assert not overlap


def test_split_is_70_15_15_stratified_and_disjoint():
    parts = {n: pd.read_csv(ROOT / "data" / "splits" / f"{n}.csv") for n in ("train", "validation", "test")}
    assert [len(parts[n]) for n in ("train", "validation", "test")] == [840, 180, 180]
    for n, p in parts.items():
        frac = p["label"].value_counts(normalize=True)
        assert all(abs(frac[lbl] - 0.25) < 0.01 for lbl in LABELS), n
    texts = [set(p["text"]) for p in parts.values()]
    assert not (texts[0] & texts[1]) and not (texts[0] & texts[2]) and not (texts[1] & texts[2])


def test_metrics_file_is_consistent_and_beats_baselines():
    m = json.loads((ROOT / "reports" / "metrics.json").read_text(encoding="utf-8"))
    for split in ("test", "challenge"):
        model_f1 = m["model"][split]["macro_f1"]
        for b in m["baselines"].values():
            assert model_f1 > b[split]["macro_f1"]
        cm = m["model"][split]["confusion_matrix"]["matrix"]
        assert sum(map(sum, cm)) == m["model"][split]["n"]
        correct = sum(cm[i][i] for i in range(4))
        assert round(correct / m["model"][split]["n"], 4) == m["model"][split]["accuracy"]
    assert len(m["challenge_errors"]) == m["model"]["challenge"]["n"] - sum(
        m["model"]["challenge"]["confusion_matrix"]["matrix"][i][i] for i in range(4))
