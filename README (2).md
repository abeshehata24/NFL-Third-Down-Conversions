# Predicting NFL Third-Down Conversions

Can the game situation before the snap predict whether an NFL offense converts on third down? This project compares three classification methods in R on three seasons of play-by-play data.

**Authors:** Alexander Diaz and Abraam Shehata
**Course:** MATH 478, Statistical Methods in Data Science, NJIT, Fall 2026

## Results

| Method | 10-fold CV error | Test accuracy | Sensitivity | Specificity |
|---|---|---|---|---|
| Always predict failure (baseline) | 0.3967 | 60.0% | 0.0% | 100.0% |
| **Logistic regression** | 0.3351 | **65.9%** | 45.5% | 79.6% |
| LDA | **0.3341** | 65.6% | 42.5% | 81.0% |
| KNN (K = 200) | 0.3478 | 64.7% | 25.7% | 90.8% |

- All three models beat the baseline by about 5 to 6 percentage points.
- Logistic regression and LDA are essentially tied. Logistic regression is easier to interpret because it gives coefficients and odds ratios.
- Yards to go is the strongest predictor. About 68% of third-and-1 plays convert, compared with about 30% of third-and-10 plays.
- Runs have higher odds of converting than passes, even after accounting for yards to go (odds ratio about 1.37).

## Data

The data is [nflverse play-by-play](https://github.com/nflverse/nflverse-data/releases/tag/pbp) for the 2023 to 2025 seasons, loaded with the `nflreadr` package. The script downloads it, so no data files are stored here.

After filtering 147,928 total plays to third-down runs and passes with a recorded outcome, 21,734 plays remain. Of those, 39.7% were converted.

**Response:** `third_down_converted` (1 = converted, 0 = not converted)

**Predictors (11):**

| Variable | Meaning |
|---|---|
| `ydstogo` | Yards needed to convert |
| `yardline_100` | Yards from the opponent's end zone |
| `qtr` | Quarter (5 = overtime) |
| `game_seconds_remaining` | Seconds left in the game |
| `score_differential` | Offense's score minus defense's score |
| `play_type` | Run or pass |
| `shotgun` | Whether the play was in shotgun formation |
| `no_huddle` | Whether the offense skipped the huddle |
| `posteam_type` | Whether the offense is home or away |
| `roof` | Stadium roof type |
| `offense_spread` | Point spread from the offense's view (positive = favored) |

Temperature and wind were dropped because 38.2% of their values were missing, mostly for indoor games.

## Method

1. **Split by game.** 80% of games go to training (17,452 plays) and 20% to testing (4,282 plays), so plays from one game never appear in both sets.
2. **10-fold cross-validation, also by game.** All three models use the same folds.
3. **Tune KNN.** K values of 1, 5, 10, 25, 50, 100, 150 and 200 were tried. Predictors were scaled using training data only.
4. **Test once.** The test set was used only for the final evaluation.

## How to run

Install the packages in R:

```r
install.packages(c("nflreadr", "dplyr", "MASS", "class"))
```

Then run `third_down_conversions.R` from top to bottom. It needs an internet connection to download the data, and the KNN cross-validation step is the slowest part.

## Limitations

- The best K was the largest value tried. Larger values failed because of too many tied distances.
- Sensitivity is low because the models use a 0.5 cutoff and most third downs fail. Lowering the cutoff would catch more conversions at the cost of more false positives.
- The predictors describe the game situation only. They don't include player quality, personnel or defensive coverage.
