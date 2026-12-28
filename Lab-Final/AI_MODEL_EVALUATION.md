# AI Model Evaluation: FixMate Service-Category Classifier

Every number in this file is copied from `ai_service/reports/metrics.json`, which is written by `ai_service/training/train.py` (run on 2026-12-20T21:17:46Z, seed 42, scikit-learn 1.10.0). Nothing was typed in by hand or rounded favourably. To reproduce, run the two commands in section 8.

## 1. Task

Given a customer's free-text problem description (English, Roman Urdu or a mix), predict which of FixMate's four launch categories should handle it. The labels are the exact app IDs from `lib/core/constants/service_categories.dart`:

| Label (`ServiceCategoryId`) | App label |
|---|---|
| `electrician` | Electrician |
| `plumber` | Plumber |
| `acTechnician` | AC Technician |
| `carpenter` | Carpenter |

## 2. Data

| Set | Type | Rows | Source |
|---|---|---|---|
| Main dataset `data/fixmate_service_requests.csv` | **Synthetic** | 1,200 (300 per class) | `data/generate_dataset.py`, seeded |
| Challenge set `data/challenge_set.csv` | **Hand-written** | 60 (15 per class) | Written separately; not produced by the generator |

**The main dataset is synthetic.** FixMate has no real customer requests yet. The generator combines hand-written problem phrases (about 20 to 30 per class, in English and Roman Urdu, in a Pakistani home-repair context) with greetings, locations, urgency and cost tails, code-switching (20%), casing changes and random one-letter typos (15%). About 12% of rows come from a "hard" list in which words from another trade appear but the right trade is clear (for example "socket near the kitchen sink is sparking" is `electrician`). Exact duplicates (case-insensitive) are removed.

Language mix of the main dataset: English 588, Roman Urdu 355, mixed 257.

**Split.** Stratified 70/15/15 with seed 42: train 840, validation 180, test 180, each exactly 25% per class. The split files are saved in `data/splits/`. A test (`tests/test_model.py`) checks that the sizes are right, the class balance holds and the splits don't overlap.

**Why a separate challenge set.** Because the synthetic rows are built from a limited set of phrases, the same core phrase can appear in train and test with different wrapping. Scores on the synthetic test split are therefore optimistic. The 60 hand-written challenge sentences use wording that is not in the generator (for example "the room stays hot even with the AC on full" or "palang ki taang toot gayi"), so they are the more honest estimate of how the model handles new phrasing. They were written before evaluation and were **not** used for training, model selection or threshold choice.

## 3. Models

| Model | Purpose |
|---|---|
| `DummyClassifier(strategy="most_frequent")` | Baseline: always predicts one class |
| `DummyClassifier(strategy="stratified")` | Baseline: random guess in class proportions |
| TF-IDF + Logistic Regression | The model used by the app |

**Model selection (validation only).** Grid: feature set ∈ {word 1-2 grams, word 1-2 grams + character 3-5 grams (`char_wb`)} × C ∈ {0.5, 1, 2, 5, 10}. Criterion: highest validation macro F1, with ties broken by lowest validation log loss.

| Features | C | Val macro F1 | Val log loss |
|---|---|---|---|
| word | 0.5 | 0.9889 | 0.6739 |
| word | 1 | 0.9889 | 0.4774 |
| word | 2 | 0.9889 | 0.3229 |
| word | 5 | 0.9944 | 0.1866 |
| word | 10 | 0.9944 | 0.1223 |
| word+char | 0.5 | 1.0000 | 0.4532 |
| word+char | 1 | 1.0000 | 0.3055 |
| word+char | 2 | 1.0000 | 0.2014 |
| word+char | 5 | 1.0000 | 0.1147 |
| **word+char** | **10** | **1.0000** | **0.0760** |

Chosen: word + char TF-IDF, C = 10. The character n-grams help with Roman Urdu spelling variation and typos. The shipped model is trained on the **training split only**, so the test and challenge results below apply to exactly the model the API serves. (scikit-learn 1.10 renames `C` to `alpha = 1/C`. The code passes `alpha`, which gives the same model.)

Note: the validation set is saturated (all word+char settings score 1.0), so the tie-break on log loss decided C. A larger C makes the model more confident. That matters for the confidence threshold (section 6).

## 4. Results on the synthetic test split (180 rows, used once)

| Model | Accuracy | Macro precision | Macro recall | Macro F1 |
|---|---|---|---|---|
| Dummy (most frequent) | 0.2500 | 0.0625 | 0.2500 | 0.1000 |
| Dummy (stratified) | 0.2167 | 0.2164 | 0.2167 | 0.2159 |
| **TF-IDF + LR** | **1.0000** | **1.0000** | **1.0000** | **1.0000** |

Per class: precision, recall and F1 are 1.0000 for all four classes (support 45 each). Confusion matrix: all 45 in each class are on the diagonal (`reports/confusion_matrix_test.png`).

**Interpretation.** A perfect score here mostly shows that the model learned the generator's vocabulary. It is **not** evidence of real-world accuracy (see section 2).

## 5. Results on the hand-written challenge set (60 rows)

| Model | Accuracy | Macro precision | Macro recall | Macro F1 |
|---|---|---|---|---|
| Dummy (most frequent) | 0.2500 | 0.0625 | 0.2500 | 0.1000 |
| Dummy (stratified) | 0.2667 | 0.2628 | 0.2667 | 0.2610 |
| **TF-IDF + LR** | **0.8833** | **0.8912** | **0.8833** | **0.8847** |

| Class | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| electrician | 0.8235 | 0.9333 | 0.8750 | 15 |
| plumber | 0.8125 | 0.8667 | 0.8387 | 15 |
| acTechnician | 0.9286 | 0.8667 | 0.8966 | 15 |
| carpenter | 1.0000 | 0.8667 | 0.9286 | 15 |

Confusion matrix (rows = true, columns = predicted), also in `reports/confusion_matrix_challenge.png`:

| True \ Predicted | electrician | plumber | acTechnician | carpenter |
|---|---|---|---|---|
| **electrician** | 14 | 1 | 0 | 0 |
| **plumber** | 1 | 13 | 1 | 0 |
| **acTechnician** | 2 | 0 | 13 | 0 |
| **carpenter** | 0 | 2 | 0 | 13 |

All 7 errors, unedited:

| Text | True | Predicted | Confidence |
|---|---|---|---|
| pankhay ka regulator kaam nahi kar raha | electrician | plumber | 0.84 |
| need to change the old iron pipes to PPR | plumber | acTechnician | 0.51 |
| install a mixer in the bathroom | plumber | electrician | 0.41 |
| the air conditioner smells like burning plastic and won't cool | acTechnician | electrician | 0.68 |
| AC ka bahar wala pankha nahi ghoomta | acTechnician | electrician | 0.57 |
| the dining chair joints are coming apart | carpenter | plumber | 0.37 |
| naya wardrobe banwana hai | carpenter | plumber | 0.34 |

**Error analysis.**
- *Unseen words and spellings:* "pankhay" (a spelling of "pankha", fan), "regulator", "mixer", "PPR", "wardrobe" (as a request to build one) and "chair joints" are not in the training vocabulary, so the model falls back on weak or misleading cues ("kaam nahi kar raha" also appears in plumbing rows).
- *Cross-trade words:* "burning" and "pankha" (fan) are strong electrician cues, so an AC whose outdoor fan has stopped, or that smells of burning, is pulled toward electrician.
- 3 of the 7 errors have confidence below 0.5, so the app flags them as "Not sure" and asks the user to choose (section 6). The other 4 are confident mistakes. This is why the app always shows the correction chips.

I did not change the dataset to fix these errors. That would tune the model to the challenge set and make it worthless as a check. They are listed as future work (section 9).

## 6. Confidence threshold

The app treats a prediction as low confidence when its top probability is below **0.5**, or when no word in the text is known to the model. A low-confidence suggestion is never applied automatically: the user must pick the category.

The threshold was fixed in advance at 0.5. It could not be tuned on validation, which is saturated: at 0.5, coverage is 0.9944 and accuracy is 1.0 on both sides. For information only, the challenge set shows the trade-off (this table was not used to choose the threshold):

| Threshold | Coverage (not flagged) | Accuracy when not flagged | Accuracy when flagged |
|---|---|---|---|
| 0.3 | 1.0000 | 0.8833 | n/a |
| 0.4 | 0.9500 | 0.9123 | 0.3333 |
| **0.5** | **0.9333** | **0.9286** | **0.2500** |
| 0.6 | 0.8667 | 0.9615 | 0.3750 |
| 0.7 | 0.8167 | 0.9796 | 0.4545 |
| 0.8 | 0.7000 | 0.9762 | 0.6667 |

At 0.5, the 4 flagged sentences are right only 25% of the time, so flagging them is useful. Raising the threshold to 0.6 or 0.7 would catch more errors but ask the user more often. That is a product decision worth revisiting once real data exists.

## 7. Explainability

For each prediction the API returns:
- the probability of all four categories, which the app shows as bars;
- the **top word/phrase features** pushing toward the predicted class. For this linear model the contribution of feature *i* to class *k* is exact: `tfidf_i × (w_k,i − mean_j w_j,i)`, the feature's share of the class's softmax log-odds against the average class;
- `word_evidence_share`, the fraction of the positive evidence that came from readable word features rather than character n-grams;
- `known_word_features`, the number of words in the text the model has seen.

Example (live API, "AC se pani tapak raha hai bedroom mein"): AC Technician 0.9683. Top terms: "ac" 1.1376, "ac se" 0.4169, "tapak raha" 0.2301, "pani tapak" 0.2301, "tapak" 0.2301.

For a low-confidence case the explanation is itself a warning sign. "install a mixer in the bathroom" gives Electrician 41% against Plumber 40%, and the top "reasons" are weak words such as "install", "the", "in" and "bathroom", because "mixer" is unknown to the model. The app shows these as they are rather than filtering them, so the customer can see that the guess is not well founded. Screenshots: `docs/screenshots/`.

Limitation: character n-gram evidence is not shown term by term, because fragments like "ak r" mean nothing to a customer. It is summarised by `word_evidence_share` instead.

## 8. Reproduce

```powershell
cd ai_service
.\.venv\Scripts\python.exe data\generate_dataset.py
.\.venv\Scripts\python.exe training\train.py
.\.venv\Scripts\python.exe -m pytest -q
```

Outputs: `models/service_classifier.joblib`, `reports/metrics.json`, `reports/evaluation_summary.md`, `reports/confusion_matrix_test.png`, `reports/confusion_matrix_challenge.png`, `data/splits/*.csv`.

## 9. Limitations and future work

- **Synthetic training data.** Real customer wording will differ. Before trusting accuracy figures, collect consented real requests (the `/feedback` endpoint is the start of this), have a person label them, and re-evaluate.
- **Closed set of four classes.** The model cannot say "none of these". For example, "my phone screen is broken" is predicted as carpenter with 0.90 confidence. The app mitigates this by always letting the user choose; an out-of-scope detector is future work.
- **Small challenge set.** With 60 sentences, each error moves accuracy by about 1.7 points, so treat 0.8833 as a rough estimate.
- **Vocabulary gaps** seen in section 5 (regulator, mixer, PPR, wardrobe, chair joints, spelling variants such as "pankhay").
- **Retraining from feedback** is not automated. Corrections should be reviewed by a person before any are used for training.
