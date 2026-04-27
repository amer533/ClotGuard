/// ضع هنا نص JSON كامل للموديل (كما صُدِّر من MATLAB) بين الثلاث شُرط.
const String kClassicModelJson = r'''
{   "featureNames": ["raw_acc_mean_x", "raw_acc_mean_y", "..."],
  "classNames": ["Walking","WalkingUpstairs","WalkingDownstairs","Sitting","Standing","Laying"],
  "model": {
    "pairs": [[1,2],[1,3],...],          // مؤشرات 1-based لكل أزواج One-vs-One
    "learners": [
      {
        "supportVectors": [[... D قيم ...], [...]],
        "alpha": [...],
        "rho": 0.123,                     // أو "bias"
        "kernel": "rbf",                  // أو "linear"/"poly"
        "gamma": 0.5                      // أو "kernelScale": s  (وساعتها نحولها داخليًا)
      }
      // ... عدد learners = عدد الأزواج في pairs
    ]
  },
  "mu":    [ ... بطول D ... ],           // اختياري (z-score)
  "sigma": [ ... بطول D ... ]            // اختياري
}
''';
