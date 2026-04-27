import 'package:flutter/material.dart';

enum ActivityLabel {
  walking,
  walkingUpstairs,
  walkingDownstairs,
  sitting,
  standing,
  laying,
}

extension ActivityLabelView on ActivityLabel {
  String get name => switch (this) {
    ActivityLabel.walking => 'Walking',
    ActivityLabel.walkingUpstairs => 'WalkingUpstairs',
    ActivityLabel.walkingDownstairs => 'WalkingDownstairs',
    ActivityLabel.sitting => 'Sitting',
    ActivityLabel.standing => 'Standing',
    ActivityLabel.laying => 'Laying',
  };

  IconData get icon => switch (this) {
    ActivityLabel.walking => Icons.directions_walk,
    ActivityLabel.walkingUpstairs => Icons.stairs,
    ActivityLabel.walkingDownstairs => Icons.stairs_outlined,
    ActivityLabel.sitting => Icons.event_seat,
    ActivityLabel.standing => Icons.accessibility_new,
    ActivityLabel.laying => Icons.bed,
  };

  Color get color => switch (this) {
    ActivityLabel.walking => Colors.tealAccent,
    ActivityLabel.walkingUpstairs => Colors.lightBlueAccent,
    ActivityLabel.walkingDownstairs => Colors.blueGrey,
    ActivityLabel.sitting => Colors.orangeAccent,
    ActivityLabel.standing => Colors.purpleAccent,
    ActivityLabel.laying => Colors.redAccent,
  };
}

ActivityLabel activityLabelFromString(String s) {
  final t = s.trim().toLowerCase();
  if (t == 'walking') return ActivityLabel.walking;
  if (t == 'walkingupstairs' || t == 'walking_upstairs') {
    return ActivityLabel.walkingUpstairs;
  }
  if (t == 'walkingdownstairs' || t == 'walking_downstairs') {
    return ActivityLabel.walkingDownstairs;
  }
  if (t == 'sitting') return ActivityLabel.sitting;
  if (t == 'standing') return ActivityLabel.standing;
  if (t == 'laying' || t == 'lying' || t == 'lyingdown') {
    return ActivityLabel.laying;
  }

  return ActivityLabel.sitting;
}

String labelText(ActivityLabel? l) => l == null ? 'Unknown' : l.name;
IconData labelIcon(ActivityLabel? l) => l?.icon ?? Icons.help_outline;
Color labelColor(ActivityLabel? l) => l?.color ?? Colors.white24;
