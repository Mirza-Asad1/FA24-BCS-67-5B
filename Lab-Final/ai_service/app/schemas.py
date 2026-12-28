from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field, field_validator, model_validator

CategoryId = Literal["electrician", "plumber", "acTechnician", "carpenter"]


def _clean(value: str) -> str:
    value = " ".join(value.split())
    if len(value) < 3:
        raise ValueError("Describe the problem in at least 3 characters.")
    return value


class PredictIn(BaseModel):
    text: str = Field(..., max_length=500, description="Customer's problem description")

    @field_validator("text")
    @classmethod
    def not_blank(cls, v: str) -> str:
        return _clean(v)


class Term(BaseModel):
    term: str
    weight: float


class Explanation(BaseModel):
    top_terms: list[Term]
    word_evidence_share: float
    known_word_features: int
    method: str


class Probability(BaseModel):
    category_id: CategoryId
    category_label: str
    probability: float


class PredictOut(BaseModel):
    category_id: CategoryId
    category_label: str
    confidence: float
    low_confidence: bool
    probabilities: list[Probability]
    explanation: Explanation
    model_version: str


class FeedbackIn(BaseModel):
    # The description is optional: clients should send it only when the user
    # consented. Without consent the server ignores it even if it is sent.
    text: str | None = Field(default=None, max_length=500)
    predicted_category: CategoryId
    corrected_category: CategoryId
    confidence: float | None = Field(default=None, ge=0, le=1)
    model_version: str | None = Field(default=None, max_length=32)
    consent: bool = False

    @field_validator("text")
    @classmethod
    def not_blank(cls, v: str | None) -> str | None:
        return None if v is None else _clean(v)

    @model_validator(mode="after")
    def text_needed_for_consent(self) -> "FeedbackIn":
        if self.consent and self.text is None:
            raise ValueError("text is required when consent is true")
        return self


class FeedbackOut(BaseModel):
    stored: bool
    text_stored: bool


class HealthOut(BaseModel):
    status: Literal["ok", "degraded"]
    model_loaded: bool
    model_version: str | None
    feedback_stored: bool
    push_ready: bool


class CategoryOut(BaseModel):
    id: CategoryId
    label: str
    description: str
