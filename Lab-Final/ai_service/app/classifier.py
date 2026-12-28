"""Loads the trained FixMate classifier and explains its predictions.

The explanation is exact for this linear model: for the predicted class k,
each feature i contributes  x_i * (w_k,i - mean_j w_j,i)  to the softmax
log-odds of class k against the average class. We show the word / phrase
features with the largest positive contributions ("why") and report how
much of the evidence came from word features vs character n-grams.
"""

from __future__ import annotations

from pathlib import Path
from typing import Any

import joblib
import numpy as np

# Exact FixMate IDs (lib/core/constants/service_categories.dart).
LABELS = ["electrician", "plumber", "acTechnician", "carpenter"]
CATEGORY_LABELS = {
    "electrician": "Electrician",
    "plumber": "Plumber",
    "acTechnician": "AC Technician",
    "carpenter": "Carpenter",
}


class ServiceClassifier:
    def __init__(self, bundle: dict[str, Any]):
        self.bundle = bundle
        self.pipeline = bundle["pipeline"]
        self.threshold: float = float(bundle["low_confidence_threshold"])
        self.classes: list[str] = [str(c) for c in self.pipeline.classes_]
        features = self.pipeline.named_steps["features"]
        self._features = features
        self._feature_names = features.get_feature_names_out()
        coef = self.pipeline.named_steps["clf"].coef_
        self._rel_coef = coef - coef.mean(axis=0, keepdims=True)

    @classmethod
    def load(cls, path: str | Path) -> "ServiceClassifier":
        return cls(joblib.load(path))

    @property
    def info(self) -> dict[str, Any]:
        b = self.bundle
        return {
            "model_version": b["model_version"],
            "trained_at": b["trained_at"],
            "algorithm": "TF-IDF + Logistic Regression",
            "features": b["features"],
            "C": b["C"],
            "dataset_type": b["dataset_type"],
            "labels": self.classes,
            "low_confidence_threshold": self.threshold,
            "test_metrics": b["test_metrics"],
            "challenge_metrics": b["challenge_metrics"],
            "sklearn_version": b["sklearn_version"],
        }

    def predict(self, text: str, top_k: int = 5) -> dict[str, Any]:
        x = self._features.transform([text])
        proba = self.pipeline.named_steps["clf"].predict_proba(x)[0]
        order = np.argsort(proba)[::-1]
        k = int(order[0])
        predicted = self.classes[k]
        confidence = float(proba[k])

        row = x.tocsr()
        idx, vals = row.indices, row.data
        contrib = vals * self._rel_coef[k, idx]
        names = self._feature_names[idx]
        is_word = np.array([n.startswith("word__") for n in names], dtype=bool)

        terms = []
        for j in np.argsort(contrib)[::-1]:
            if not is_word[j] or contrib[j] <= 0:
                continue
            terms.append({"term": names[j].split("__", 1)[1], "weight": round(float(contrib[j]), 4)})
            if len(terms) >= top_k:
                break

        pos = contrib[contrib > 0]
        word_pos = contrib[(contrib > 0) & is_word].sum()
        total_pos = pos.sum()
        known_words = int(is_word.sum())

        return {
            "category_id": predicted,
            "category_label": CATEGORY_LABELS[predicted],
            "confidence": round(confidence, 4),
            "low_confidence": confidence < self.threshold or known_words == 0,
            "probabilities": [
                {"category_id": self.classes[i], "category_label": CATEGORY_LABELS[self.classes[i]],
                 "probability": round(float(proba[i]), 4)}
                for i in order
            ],
            "explanation": {
                "top_terms": terms,
                "word_evidence_share": round(float(word_pos / total_pos), 4) if total_pos > 0 else 0.0,
                "known_word_features": known_words,
                "method": "linear contribution: tfidf value x (class coefficient - mean coefficient)",
            },
            "model_version": self.bundle["model_version"],
        }
