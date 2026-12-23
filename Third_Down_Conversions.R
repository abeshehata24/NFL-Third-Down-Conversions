library(nflreadr)
library(dplyr)

pbp <- load_pbp(2023:2025)
nrow(pbp)

names(pbp)

third_down <- pbp %>%
  filter(down == 3,
         play_type %in% c("run", "pass"),
         qb_kneel == 0,
         qb_spike == 0,
         third_down_converted == 1 | third_down_failed == 1)

nrow(third_down)
table(third_down$season)
mean(third_down$third_down_converted)
         

third_down_data <- third_down %>%
  select(third_down_converted, ydstogo, qtr, game_seconds_remaining, 
         score_differential, yardline_100, play_type, shotgun, 
         no_huddle, posteam_type, roof, temp, wind, spread_line, game_id)

ncol(third_down_data)

colSums(is.na(third_down_data))

table(third_down_data$roof, is.na(third_down_data$temp))
sum(is.na(third_down_data$temp) != is.na(third_down_data$wind))

third_down_data <- third_down_data %>%
  select(-temp, -wind)

ncol(third_down_data)
colSums(is.na(third_down_data))

str(third_down_data)

third_down_data <- third_down_data %>%
  mutate(third_down_converted = factor(third_down_converted),
         qtr = factor(qtr),
         play_type = factor(play_type),
         posteam_type = factor(posteam_type),
         roof = factor(roof))

str(third_down_data)

third_down_data <- third_down_data %>%
  mutate(offense_spread = ifelse(posteam_type == "home", spread_line, -spread_line)) %>%
  select(-spread_line)

table(third_down_data$qtr)
summary(third_down_data$game_seconds_remaining[third_down_data$qtr == 5])

dim(third_down_data)
str(third_down_data)

eda <- third_down_data %>%
  mutate(converted = as.numeric(as.character(third_down_converted)))

class_balance <- eda %>%
  group_by(third_down_converted) %>%
  summarise(plays = n(), .groups = "drop") %>%
  mutate(percent = round(100 * plays / sum(plays), 1))
print(class_balance)

majority_accuracy <- max(class_balance$percent)
print(majority_accuracy)

summary(eda %>%
          select(ydstogo, yardline_100, game_seconds_remaining,
                 score_differential, offense_spread))

yards_rates <- eda %>%
  filter(!is.na(ydstogo)) %>%
  group_by(ydstogo) %>%
  summarise(plays = n(), conversion_rate = mean(converted),
            .groups = "drop")
print(yards_rates)

play_rates <- eda %>%
  group_by(play_type) %>%
  summarise(plays = n(), conversion_rate = mean(converted),
            median_ydstogo = median(ydstogo, na.rm = TRUE),
            .groups = "drop")
print(play_rates)

eda <- eda %>%
  mutate(distance_group = cut(ydstogo,
                             breaks = c(-Inf, 3, 6, 10, Inf),
                             labels = c("<=3", "4-6", "7-10", ">10")))
run_pass_distance <- eda %>%
  filter(!is.na(distance_group)) %>%
  group_by(distance_group, play_type) %>%
  summarise(plays = n(), conversion_rate = mean(converted),
            .groups = "drop")
print(run_pass_distance)

eda <- eda %>%
  mutate(spread_group = cut(offense_spread,
                           breaks = c(-Inf, -7, 0, 7, Inf),
                           labels = c("<= -7", "(-7, 0]", "(0, 7]", "> 7")))
spread_rates <- eda %>%
  filter(!is.na(spread_group)) %>%
  group_by(spread_group) %>%
  summarise(plays = n(), conversion_rate = mean(converted),
            .groups = "drop")
print(spread_rates)

yards_q <- quantile(eda$ydstogo, c(0.25, 0.75), na.rm = TRUE)
yards_upper <- yards_q[2] + 1.5 * IQR(eda$ydstogo, na.rm = TRUE)
print(yards_upper)
sum(eda$ydstogo > yards_upper, na.rm = TRUE)
range(eda$ydstogo, na.rm = TRUE)

print(yards_rates %>% filter(ydstogo > 20))

print(round(cor(eda %>%
                  select(ydstogo, yardline_100, game_seconds_remaining,
                         score_differential, offense_spread),
                use = "complete.obs"), 2))

old_par <- par(mfrow = c(2, 3), mar = c(4.5, 4, 3, 1))

barplot(class_balance$percent,
        names.arg = ifelse(class_balance$third_down_converted == "1",
                           "Converted", "Failed"),
        col = c("steelblue", "darkorange"), ylim = c(0, 100),
        main = "1. Class balance", ylab = "Percent of plays")

plot(yards_rates$ydstogo, 100 * yards_rates$conversion_rate,
     type = "b", pch = 16, col = "steelblue", ylim = c(0, 100),
     xlim = c(0, max(40, yards_rates$ydstogo)),
     main = "2. Conversion by distance",
     xlab = "Yards to go", ylab = "Conversion rate (%)")

barplot(100 * play_rates$conversion_rate,
        names.arg = play_rates$play_type,
        col = c("steelblue", "darkorange"), ylim = c(0, 100),
        main = "3. Run versus pass", ylab = "Conversion rate (%)")

barplot(100 * spread_rates$conversion_rate,
        names.arg = spread_rates$spread_group,
        col = "steelblue", ylim = c(0, 100),
        main = "4. Conversion by spread",
        xlab = "Offense spread (points)", ylab = "Conversion rate (%)")

hist(eda$ydstogo, breaks = seq(-0.5,
                              max(40, eda$ydstogo, na.rm = TRUE) + 0.5,
                              by = 1),
     col = "lightblue", main = "5. Yards-to-go distribution",
     xlab = "Yards to go", ylab = "Number of plays")
boxplot(eda$ydstogo, horizontal = TRUE, col = "lightblue",
        main = "6. Yards-to-go outliers", xlab = "Yards to go")
par(old_par)

# Train test split by game 80 train 20 test
set.seed(1)
games <- unique(third_down_data$game_id)
train_games <- sample(games, size = round(0.8 * length(games)))

train <- third_down_data %>% filter(game_id %in% train_games)
test  <- third_down_data %>% filter(!game_id %in% train_games) %>% select(-game_id)

# Assign each training game to one of 10 folds
train_game_ids <- unique(train$game_id)
game_folds <- sample(rep(1:10, length.out = length(train_game_ids)))
train$fold <- game_folds[match(train$game_id, train_game_ids)]
train <- train %>% select(-game_id)

# Check sizes, conversion rates, and fold sizes
nrow(train); nrow(test)
mean(train$third_down_converted == "1")
mean(test$third_down_converted == "1")
table(train$fold)


model_vars <- third_down_converted ~ ydstogo + qtr + game_seconds_remaining +
  score_differential + yardline_100 + play_type + shotgun + no_huddle +
  posteam_type + roof + offense_spread

# 10-fold CV for logistic regression
cv_error_logreg <- numeric(10)

for (k in 1:10) {
  cv_train <- train %>% filter(fold != k)   # 9 folds to fit
  cv_val   <- train %>% filter(fold == k)   # 1 fold to check
  
  fit   <- glm(model_vars, data = cv_train, family = binomial)
  probs <- predict(fit, newdata = cv_val, type = "response")
  preds <- ifelse(probs > 0.5, "1", "0")
  
  cv_error_logreg[k] <- mean(preds != cv_val$third_down_converted)
}

cv_error_logreg        # error rate for each fold
mean(cv_error_logreg)  # average CV error rate

# Final logistic regression fit on all training data
logreg_fit <- glm(model_vars, data = train, family = binomial)
summary(logreg_fit)


# 10-fold CV for LDA 
cv_error_lda <- numeric(10)

for (k in 1:10) {
  cv_train <- train %>% filter(fold != k)
  cv_val   <- train %>% filter(fold == k)
  
  fit   <- MASS::lda(model_vars, data = cv_train)
  preds <- predict(fit, newdata = cv_val)$class
  
  cv_error_lda[k] <- mean(preds != cv_val$third_down_converted)
}

cv_error_lda        # error rate for each fold
mean(cv_error_lda)  # average CV error rate

# Final LDA fit on all training data
lda_fit <- MASS::lda(model_vars, data = train)
lda_fit 



library(class)   # for knn() 

# Turn predictors into a numeric matrix (factors become 0/1 dummy columns)
X_train <- model.matrix(model_vars, data = train)[, -1]   # [, -1] drops the intercept column
y_train <- train$third_down_converted
X_test  <- model.matrix(model_vars, data = test)[, -1]
y_test  <- test$third_down_converted

# Values of K to try
k_values <- c(1, 5, 10, 25, 50, 100, 150, 200)
cv_error_knn <- matrix(NA, nrow = 10, ncol = length(k_values))

set.seed(1)   
for (f in 1:10) {
  in_val <- train$fold == f
  
  # Scale using the mean and std of the 9 fitting folds only 
  centers <- colMeans(X_train[!in_val, ])
  sds     <- apply(X_train[!in_val, ], 2, sd)
  X_fit <- scale(X_train[!in_val, ], center = centers, scale = sds)
  X_val <- scale(X_train[in_val, ],  center = centers, scale = sds)
  
  for (j in seq_along(k_values)) {
    preds <- knn(X_fit, X_val, y_train[!in_val], k = k_values[j])
    cv_error_knn[f, j] <- mean(preds != y_train[in_val])
  }
}

# Average CV error for each K, and the best K
mean_cv_knn <- colMeans(cv_error_knn)
data.frame(k = k_values, cv_error = round(mean_cv_knn, 4))
best_k <- k_values[which.min(mean_cv_knn)]
best_k



# Final evaluation on the test set

# Baseline:
baseline_pred <- factor(rep("0", nrow(test)), levels = c("0", "1"))

# Logistic regression
logreg_probs <- predict(logreg_fit, newdata = test, type = "response")
logreg_pred  <- factor(ifelse(logreg_probs > 0.5, "1", "0"), levels = c("0", "1"))

# LDA
lda_pred <- predict(lda_fit, newdata = test)$class

# KNN with the best K, scaled using the full training set's mean and std
centers   <- colMeans(X_train)
sds       <- apply(X_train, 2, sd)
X_train_s <- scale(X_train, center = centers, scale = sds)
X_test_s  <- scale(X_test,  center = centers, scale = sds)
set.seed(1)
knn_pred  <- knn(X_train_s, X_test_s, y_train, k = best_k)

# Function to calculate the performance measures from a confusion matrix
get_metrics <- function(pred, actual) {
  cm <- table(Predicted = pred, Actual = actual)
  TP <- cm["1", "1"]; TN <- cm["0", "0"]
  FP <- cm["1", "0"]; FN <- cm["0", "1"]
  c(accuracy    = (TP + TN) / sum(cm),
    error       = (FP + FN) / sum(cm),
    sensitivity = TP / (TP + FN),
    specificity = TN / (TN + FP))
}

# Confusion matrices
table(Predicted = logreg_pred, Actual = y_test)
table(Predicted = lda_pred,    Actual = y_test)
table(Predicted = knn_pred,    Actual = y_test)

# Comparison table
baseline_cv <- mean(tapply(train$third_down_converted == "1", train$fold, mean))
results <- data.frame(
  method   = c("Baseline (always 0)", "Logistic regression", "LDA", paste0("KNN (K = ", best_k, ")")),
  cv_error = c(baseline_cv, mean(cv_error_logreg), mean(cv_error_lda), min(mean_cv_knn)),
  rbind(get_metrics(baseline_pred, y_test),
        get_metrics(logreg_pred,   y_test),
        get_metrics(lda_pred,      y_test),
        get_metrics(knn_pred,      y_test))
)
results[, -1] <- round(results[, -1], 4)
results

