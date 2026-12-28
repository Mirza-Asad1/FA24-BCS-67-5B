"""Train and evaluate the FixMate service-category classifier.

Steps (all numbers in the reports come from this script's real output):
1. Load the synthetic dataset (data/fixmate_service_requests.csv).
2. Stratified 70/15/15 train/validation/test split, fixed seed.
3. Baselines: DummyClassifier (most_frequent, stratified).
4. TF-IDF + Logistic Regression; feature set and C chosen on VALIDATION only.
5. The chosen model (trained on the training split only) is evaluated once on
   the TEST split, and on a separate hand-written challenge set that was not
   generated from the dataset templates.
6. Saves the model bundle, metrics.json, confusion matrices and a markdown
   summary.

Run from ai_service/:  python training/train.py
"""

from __future__ import annotations

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

import joblib
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
import sklearn  # noqa: E402
from sklearn.dummy import DummyClassifier  # noqa: E402
from sklearn.feature_extraction.text import TfidfVectorizer  # noqa: E402
from sklearn.linear_model import LogisticRegression  # noqa: E402
from sklearn.metrics import (  # noqa: E402
    accuracy_score,
    classification_report,
    confusion_matrix,
    log_loss,
    precision_recall_fscore_support,
)
from sklearn.model_selection import train_test_split  # noqa: E402
from sklearn.pipeline import FeatureUnion, Pipeline  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from app.classifier import LABELS, ServiceClassifier  # noqa: E402

SEED = 42
DATA = ROOT / "data" / "fixmate_service_requests.csv"
CHALLENGE = ROOT / "data" / "challenge_set.csv"
SPLITS = ROOT / "data" / "splits"
MODELS = ROOT / "models"
REPORTS = ROOT / "reports"
MODEL_VERSION = "1.0.0"
LOW_CONFIDENCE_THRESHOLD = 0.5
C_GRID = [0.5, 1.0, 2.0, 5.0, 10.0]
FEATURE_SETS = ["word", "word+char"]


def build_pipeline(feature_set: str, c: float) -> Pipeline:
    parts = [("word", TfidfVectorizer(analyzer="word", ngram_range=(1, 2),
                                       lowercase=True, sublinear_tf=True, min_df=1))]
    if feature_set == "word+char":
        parts.append(("char", TfidfVectorizer(analyzer="char_wb", ngram_range=(3, 5),
                                               lowercase=True, sublinear_tf=True, min_df=2)))
    return Pipeline([
        ("features", FeatureUnion(parts)),
        # scikit-learn 1.10 deprecates C in favour of alpha = 1 / C (identical model).
        ("clf", LogisticRegression(alpha=1.0 / c, max_iter=5000, random_state=SEED)),
    ])


def metrics_for(y_true, y_pred) -> dict:
    p, r, f, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=LABELS, average="macro", zero_division=0)
    wp, wr, wf, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=LABELS, average="weighted", zero_division=0)
    report = classification_report(
        y_true, y_pred, labels=LABELS, output_dict=True, zero_division=0)
    return {
        "n": int(len(y_true)),
        "accuracy": round(float(accuracy_score(y_true, y_pred)), 4),
        "macro_precision": round(float(p), 4),
        "macro_recall": round(float(r), 4),
        "macro_f1": round(float(f), 4),
        "weighted_f1": round(float(wf), 4),
        "per_class": {
            lbl: {k: round(float(report[lbl][k]), 4) if k != "support" else int(report[lbl][k])
                  for k in ("precision", "recall", "f1-score", "support")}
            for lbl in LABELS
        },
        "confusion_matrix": {
            "labels": LABELS,
            "matrix": confusion_matrix(y_true, y_pred, labels=LABELS).tolist(),
        },
    }


def plot_cm(cm: list[list[int]], title: str, path: Path) -> None:
    arr = np.array(cm)
    fig, ax = plt.subplots(figsize=(5.5, 4.5))
    im = ax.imshow(arr, cmap="Greens")
    ax.set_xticks(range(len(LABELS)), LABELS, rotation=30, ha="right")
    ax.set_yticks(range(len(LABELS)), LABELS)
    ax.set_xlabel("Predicted")
    ax.set_ylabel("True")
    ax.set_title(title)
    for i in range(arr.shape[0]):
        for j in range(arr.shape[1]):
            ax.text(j, i, str(arr[i, j]), ha="center", va="center",
                    color="white" if arr[i, j] > arr.max() / 2 else "black")
    fig.colorbar(im, ax=ax)
    fig.tight_layout()
    fig.savefig(path, dpi=150)
    plt.close(fig)


def threshold_table(proba: np.ndarray, y_true: np.ndarray, classes: np.ndarray) -> list[dict]:
    top = proba.max(axis=1)
    pred = classes[proba.argmax(axis=1)]
    rows = []
    for t in [0.3, 0.4, 0.5, 0.6, 0.7, 0.8]:
        mask = top >= t
        rows.append({
            "threshold": t,
            "coverage": round(float(mask.mean()), 4),
            "accuracy_when_confident": round(float((pred[mask] == y_true[mask]).mean()), 4) if mask.any() else None,
            "accuracy_when_flagged_low": round(float((pred[~mask] == y_true[~mask]).mean()), 4) if (~mask).any() else None,
        })
    return rows


def md_metrics_row(name: str, m: dict) -> str:
    return (f"| {name} | {m['accuracy']:.4f} | {m['macro_precision']:.4f} | "
            f"{m['macro_recall']:.4f} | {m['macro_f1']:.4f} |")


def md_cm(m: dict) -> str:
    lines = ["| True \\ Predicted | " + " | ".join(LABELS) + " |",
             "|---|" + "---|" * len(LABELS)]
    for lbl, row in zip(LABELS, m["confusion_matrix"]["matrix"]):
        lines.append(f"| **{lbl}** | " + " | ".join(str(v) for v in row) + " |")
    return "\n".join(lines)


def md_per_class(m: dict) -> str:
    lines = ["| Class | Precision | Recall | F1 | Support |", "|---|---|---|---|---|"]
    for lbl in LABELS:
        pc = m["per_class"][lbl]
        lines.append(f"| {lbl} | {pc['precision']:.4f} | {pc['recall']:.4f} | "
                     f"{pc['f1-score']:.4f} | {pc['support']} |")
    return "\n".join(lines)


def main() -> None:
    SPLITS.mkdir(parents=True, exist_ok=True)
    MODELS.mkdir(parents=True, exist_ok=True)
    REPORTS.mkdir(parents=True, exist_ok=True)

    df = pd.read_csv(DATA)
    assert set(df["label"]) == set(LABELS), "dataset labels must match FixMate categories"
    challenge = pd.read_csv(CHALLENGE)

    train_df, temp_df = train_test_split(df, test_size=0.30, stratify=df["label"], random_state=SEED)
    val_df, test_df = train_test_split(temp_df, test_size=0.50, stratify=temp_df["label"], random_state=SEED)
    for name, part in (("train", train_df), ("validation", val_df), ("test", test_df)):
        part.to_csv(SPLITS / f"{name}.csv", index=False)

    X_tr, y_tr = train_df["text"].tolist(), train_df["label"].to_numpy()
    X_va, y_va = val_df["text"].tolist(), val_df["label"].to_numpy()
    X_te, y_te = test_df["text"].tolist(), test_df["label"].to_numpy()
    X_ch, y_ch = challenge["text"].tolist(), challenge["label"].to_numpy()

    results: dict = {
        "model_version": MODEL_VERSION,
        "trained_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "sklearn_version": sklearn.__version__,
        "seed": SEED,
        "dataset": {
            "file": "data/fixmate_service_requests.csv",
            "type": "synthetic",
            "rows": int(len(df)),
            "class_counts": {k: int(v) for k, v in df["label"].value_counts().sort_index().items()},
            "language_counts": {k: int(v) for k, v in df["language"].value_counts().sort_index().items()},
            "split_sizes": {"train": len(train_df), "validation": len(val_df), "test": len(test_df)},
            "split_class_counts": {
                name: {k: int(v) for k, v in part["label"].value_counts().sort_index().items()}
                for name, part in (("train", train_df), ("validation", val_df), ("test", test_df))
            },
            "challenge_set": {"file": "data/challenge_set.csv", "type": "hand-written", "rows": int(len(challenge))},
        },
    }

    # ---- baselines ----
    baselines = {}
    for strategy in ("most_frequent", "stratified"):
        dummy = DummyClassifier(strategy=strategy, random_state=SEED).fit(X_tr, y_tr)
        baselines[f"dummy_{strategy}"] = {
            "validation": metrics_for(y_va, dummy.predict(X_va)),
            "test": metrics_for(y_te, dummy.predict(X_te)),
            "challenge": metrics_for(y_ch, dummy.predict(X_ch)),
        }
    results["baselines"] = baselines

    # ---- model selection on validation only ----
    search = []
    best = None
    for fs in FEATURE_SETS:
        for c in C_GRID:
            pipe = build_pipeline(fs, c).fit(X_tr, y_tr)
            proba = pipe.predict_proba(X_va)
            m = metrics_for(y_va, pipe.classes_[proba.argmax(axis=1)])
            ll = float(log_loss(y_va, proba, labels=pipe.classes_))
            row = {"features": fs, "C": c, "val_macro_f1": m["macro_f1"],
                   "val_accuracy": m["accuracy"], "val_log_loss": round(ll, 4)}
            search.append(row)
            key = (m["macro_f1"], -ll)
            if best is None or key > best[0]:
                best = (key, fs, c)
    _, best_fs, best_c = best
    results["model_selection"] = {
        "criterion": "highest validation macro F1, ties broken by lowest validation log loss",
        "grid": search,
        "chosen": {"features": best_fs, "C": best_c},
    }

    model = build_pipeline(best_fs, best_c).fit(X_tr, y_tr)
    classes = model.classes_
    val_proba = model.predict_proba(X_va)
    test_proba = model.predict_proba(X_te)
    ch_proba = model.predict_proba(X_ch)
    results["model"] = {
        "name": "TF-IDF + Logistic Regression",
        "features": best_fs,
        "C": best_c,
        "trained_on": "train split only (validation used for selection, test used once)",
        "validation": metrics_for(y_va, classes[val_proba.argmax(axis=1)]),
        "test": metrics_for(y_te, classes[test_proba.argmax(axis=1)]),
        "challenge": metrics_for(y_ch, classes[ch_proba.argmax(axis=1)]),
    }
    results["low_confidence"] = {
        "threshold": LOW_CONFIDENCE_THRESHOLD,
        "validation_table": threshold_table(val_proba, y_va, classes),
        "challenge_table": threshold_table(ch_proba, y_ch, classes),
    }

    # challenge-set mistakes, listed in full for honesty
    ch_pred = classes[ch_proba.argmax(axis=1)]
    results["challenge_errors"] = [
        {"text": t, "true": y, "predicted": p, "confidence": round(float(c), 4)}
        for t, y, p, c in zip(X_ch, y_ch, ch_pred, ch_proba.max(axis=1)) if y != p
    ]

    bundle = {
        "pipeline": model,
        "labels": LABELS,
        "low_confidence_threshold": LOW_CONFIDENCE_THRESHOLD,
        "model_version": MODEL_VERSION,
        "trained_at": results["trained_at"],
        "features": best_fs,
        "C": best_c,
        "sklearn_version": sklearn.__version__,
        "dataset_type": "synthetic",
        "test_metrics": {k: results["model"]["test"][k] for k in
                         ("accuracy", "macro_precision", "macro_recall", "macro_f1")},
        "challenge_metrics": {k: results["model"]["challenge"][k] for k in
                              ("accuracy", "macro_precision", "macro_recall", "macro_f1")},
    }
    joblib.dump(bundle, MODELS / "service_classifier.joblib")

    # example explanations from the saved model
    clf = ServiceClassifier.load(MODELS / "service_classifier.joblib")
    examples = ["pankha nahi chal raha", "water dripping from the AC indoor unit",
                "socket near the sink is sparking", "the bedroom door won't latch",
                "my phone screen is broken"]
    results["example_predictions"] = [clf.predict(t) for t in examples]

    (REPORTS / "metrics.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    plot_cm(results["model"]["test"]["confusion_matrix"]["matrix"],
            "Test split (synthetic)", REPORTS / "confusion_matrix_test.png")
    plot_cm(results["model"]["challenge"]["confusion_matrix"]["matrix"],
            "Hand-written challenge set", REPORTS / "confusion_matrix_challenge.png")

    # ---- markdown summary ----
    mdl = results["model"]
    md = [
        "# Generated evaluation summary",
        "",
        f"_Generated by `training/train.py` on {results['trained_at']} (seed {SEED}, scikit-learn {sklearn.__version__})._",
        "",
        f"Dataset: **synthetic**, {len(df)} rows; split train {len(train_df)} / validation {len(val_df)} / test {len(test_df)} (stratified).",
        f"Challenge set: **hand-written**, {len(challenge)} rows, not produced by the generator.",
        "",
        f"Chosen model: TF-IDF ({best_fs}) + Logistic Regression, C={best_c} (selected on validation).",
        "",
        "## Test split",
        "",
        "| Model | Accuracy | Macro precision | Macro recall | Macro F1 |",
        "|---|---|---|---|---|",
        md_metrics_row("Dummy (most frequent)", baselines["dummy_most_frequent"]["test"]),
        md_metrics_row("Dummy (stratified)", baselines["dummy_stratified"]["test"]),
        md_metrics_row("TF-IDF + LR", mdl["test"]),
        "",
        md_per_class(mdl["test"]),
        "",
        md_cm(mdl["test"]),
        "",
        "## Hand-written challenge set",
        "",
        "| Model | Accuracy | Macro precision | Macro recall | Macro F1 |",
        "|---|---|---|---|---|",
        md_metrics_row("Dummy (most frequent)", baselines["dummy_most_frequent"]["challenge"]),
        md_metrics_row("Dummy (stratified)", baselines["dummy_stratified"]["challenge"]),
        md_metrics_row("TF-IDF + LR", mdl["challenge"]),
        "",
        md_per_class(mdl["challenge"]),
        "",
        md_cm(mdl["challenge"]),
        "",
        "### Challenge-set errors",
        "",
        "| Text | True | Predicted | Confidence |",
        "|---|---|---|---|",
        *[f"| {e['text']} | {e['true']} | {e['predicted']} | {e['confidence']:.2f} |"
          for e in results["challenge_errors"]],
        "",
    ]
    (REPORTS / "evaluation_summary.md").write_text("\n".join(md), encoding="utf-8")

    print(json.dumps({
        "chosen": results["model_selection"]["chosen"],
        "test": {k: mdl["test"][k] for k in ("accuracy", "macro_f1")},
        "challenge": {k: mdl["challenge"][k] for k in ("accuracy", "macro_f1")},
        "dummy_test_macro_f1": {k: v["test"]["macro_f1"] for k, v in baselines.items()},
        "challenge_errors": len(results["challenge_errors"]),
    }, indent=2))


if __name__ == "__main__":
    main()
