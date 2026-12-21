# ShilpHub — AI Recommendations Technical Documentation

ShilpHub implements **exactly two** approved recommendation features using deterministic, explainable **rule-based scoring**.

> **Important Disclosure:** Neither feature uses a trained machine-learning model, LLM, paid AI API, random scoring, or fabricated ratings. Every score is reproducible and accompanied by human-readable factor breakdowns.

---

## Source Files

- Contracts: [ai_recommendation_contracts.dart](lib/services/ai_recommendation_contracts.dart)
- Implementation: [explainable_ai_services.dart](lib/services/explainable_ai_services.dart)
- Geo helper (Haversine): [geo_utils.dart](lib/core/utils/geo_utils.dart)
- Contractor-side UI: [job_detail_screen.dart](lib/features/jobs/presentation/screens/job_detail_screen.dart) (`_SuggestedWorkersPanel`)
- Worker-side UI: [jobs_screen.dart](lib/features/jobs/presentation/screens/jobs_screen.dart) (`_RecommendedJobsPanel`)
- Primary material ranking UI: [materials_screen.dart](lib/features/materials/presentation/screens/materials_screen.dart)
- Alternative materials & suppliers UI: [material_detail_screen.dart](lib/features/materials/presentation/screens/material_detail_screen.dart) (`_MaterialAlternativesPanel`)
- Unit tests: [marketplace_and_ai_test.dart](test/marketplace_and_ai_test.dart)
- Widget tests: [ai_recommendations_ui_test.dart](test/ai_recommendations_ui_test.dart)

---

## Feature 1: AI Worker–Job Matching

Provides symmetric ranking for both sides of the marketplace:
- `ExplainableRecommendationEngine.rankWorkersForJob(job, workers)`
- `ExplainableRecommendationEngine.rankJobsForWorker(worker, jobs)`

### Weights (Total = 100 pts)

| Feature | Max Points | Formula / Rule | Missing-Data Handling |
| :--- | :---: | :--- | :--- |
| Skills overlap | 40 | `(\|required ∩ worker\| / \|required\|) × 40` (case-insensitive) | Neutral **20 pts** if job lists no required skills |
| Availability | 15 | `15` if `isAvailable == true`, else `0` | `0` if occupied |
| Experience | 15 | `min(15, max(0, experienceYears) × 2.0)` | `0` if `0` years |
| Location proximity | 15 | `max(0, 15 × (1 − distanceKm / 100))` (Haversine straight-line) | `10 pts` on area text match; `0` if absent |
| Wage alignment | 15 | `15` if `jobSalary ≥ expectedWage`; else `15 × (jobSalary / expectedWage)` | Neutral **7.5 pts** if missing or units differ |

### Score Normalization & Missing-Data Handling

- Raw feature points are summed (`total`) and normalized to an integer score in `[0, 100]` using `total.round().clamp(0, 100)`.
- Empty candidate lists return `const []`.
- Missing coordinates fall back to case-insensitive area text matching (`10 pts`) for Worker–Job Matching and `0 pts` with an explicit reason for Material Recommendation.
- Missing or unit-mismatched wage preferences receive neutral half-credit (`7.5 pts`).
- Missing or zero `requiredSkills` receive neutral half-credit (`20 pts`).

### Deterministic Tie-Breaking

1. `score` descending
2. `distanceKm` ascending (`null` last)
3. `experienceYears` descending (for workers) or `salary` descending (for jobs)

### Example Calculation — Worker–Job Matching

- **Job:** `requiredSkills = ["Masonry"]`, `salary = ₹1000/day`, Pune `(18.52, 73.85)`
- **Worker A:** `skills = ["Masonry"]`, `isAvailable = true`, `experienceYears = 8`, `expectedWage = ₹950/day`, `(18.53, 73.86)` (~1.5 km)
  - Skills: `1/1 × 40 = 40`
  - Availability: `15`
  - Experience: `min(15, 16) = 15`
  - Proximity: `15 × (1 − 1.5/100) ≈ 14.8`
  - Wage: `₹1000 ≥ ₹950 → 15`
  - **Total:** `round(99.8) = 100 / 100`

---

## Feature 2: AI Material & Supplier Recommendation

- `ExplainableRecommendationEngine.recommendMaterials(materials, minQuantity, siteLocation, preferredCategory, queryName)`
- `ExplainableRecommendationEngine.suggestMaterialAlternatives(target, catalog, minQuantity, siteLocation, limit)`

### Weights (Total = 100 pts)

| Feature | Max Points | Formula / Rule | Missing-Data Handling |
| :--- | :---: | :--- | :--- |
| Stock availability | 35 | `35` if `quantity ≥ required`; `35 × (quantity / required)` if `0 < quantity < required`; `0` if out of stock | Defaults `required = 1` if omitted/non-positive |
| Price competitiveness | 30 | `30 × (1 − (price − minPrice) / (maxPrice − minPrice))` within filtered candidate set | Neutral **20 pts** if all candidates share one price |
| Location proximity | 25 | `max(0, 25 × (1 − distanceKm / 100))` (Haversine straight-line) | `0` with explicit reason if coordinates missing |
| Supplier verification | 10 | `10` if `supplierVerified == true` (real `profiles.is_verified` flag) | `0` if unverified |

> **Ratings note:** `public.materials` / `public.profiles` do not currently store a live supplier-rating column, so **no rating score is fabricated**. Only the real `is_verified` boolean is used.

### Alternative Suggestions

`suggestMaterialAlternatives` excludes the target listing and out-of-stock rows, filters to the same category, ranks remaining listings using `recommendMaterials`, and prioritizes **distinct suppliers** ahead of same-supplier alternatives.

### Example Calculation — Material & Supplier Recommendation

- **Site:** Baner, Pune `(18.56, 73.79)`, `minQuantity = 20`
- **Candidate A:** `price = ₹390/bag`, `quantity = 100`, `(18.55, 73.80)` (~1.5 km), `supplierVerified = true`
- **Candidate B:** `price = ₹520/bag`, `quantity = 0`, `(19.07, 72.87)` (~112 km), `supplierVerified = false`
- **For Candidate A:**
  - Stock: `100 ≥ 20 → 35`
  - Price: `30 × (1 − (390 − 390) / (520 − 390)) = 30`
  - Proximity: `25 × (1 − 1.5/100) ≈ 24.6`
  - Verification: `true → 10`
  - **Total:** `round(99.6) = 100 / 100`
- **For Candidate B:**
  - Stock: `0`
  - Price: `0`
  - Proximity: `max(0, 25 × (1 − 112/100)) = 0`
  - Verification: `0`
  - **Total:** `0 / 100`

### Deterministic Tie-Breaking

1. `score` descending
2. `distanceKm` ascending (`null` last)
3. `price` ascending

---

## Evaluation Methodology & Privacy

- **Automated unit verification:** [marketplace_and_ai_test.dart](test/marketplace_and_ai_test.dart) verifies normalized bounds `[0, 100]`, correct ordering of strong vs. weak candidates, wage mismatch/missing-data neutral handling, symmetric `rankJobsForWorker`, empty-list safety, and distinct-supplier alternative prioritization.
- **Automated widget verification:** [ai_recommendations_ui_test.dart](test/ai_recommendations_ui_test.dart) verifies worker-side job recommendation rendering, missing worker profile prompt, and out-of-stock material alternatives prioritizing distinct verified suppliers while excluding out-of-stock items.
- **Privacy & RLS compliance:** Calculations consume only public safe fields (`approx_latitude`, `approx_longitude`, `location`, `is_verified`, `quantity`, `price`, `skills`, `expected_wage`). Exact `warehouse_address`, `yard_address`, emails, and phone numbers are never accessed.
- **No fabricated ML metrics:** Because both features are deterministic rule-based algorithms, accuracy percentages are intentionally **not** reported. Evaluation focuses on determinism, score-bound invariants, ordering correctness, explainability, missing-data resilience, and privacy compliance.

## Limitations

- Rule-based heuristic weights have not been calibrated against historical conversion or click-through data.
- Distances are approximate **straight-line Haversine** distances from rounded public coordinates (~1.1 km precision); road distance is calculated separately by the authenticated `calculate-route` Edge Function only for active orders/rentals.
- Supplier ratings are intentionally omitted until a real verified-review schema is introduced.
