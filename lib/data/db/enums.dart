// DB'ye enum'ın adı (name) olarak yazılır: sırayı değiştirmek güvenli,
// bir değerin adını değiştirmek migration gerektirir.

enum FoodSource { manual, kyk, iyte, turkomp, ai, openFoodFacts }

enum RoutineKind { check, counter }

enum DataSource { manual, healthConnect, samsungCsv, samsungSdk }

enum MuscleGroup {
  chest,
  back,
  shoulders,
  biceps,
  triceps,
  forearms,
  quads,
  hamstrings,
  glutes,
  calves,
  abs,
  fullBody,
}

enum PhotoPose { front, side, back }
