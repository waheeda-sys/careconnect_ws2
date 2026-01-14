import 'package:flutter/material.dart';

enum TaskCategory {
  health,
  medication,
  wellness;

  String get label {
    switch (this) {
      case TaskCategory.health:
        return 'Health';
      case TaskCategory.medication:
        return 'Medication';
      case TaskCategory.wellness:
        return 'Wellness';
    }
  }
}

class TaskItem {
  final String id;
  final String title;
  final String subtitle;
  final TaskCategory category;
  final TimeOfDay time;
  bool isCompleted;
  final IconData icon;
  final Color color;
  final String? medicationId;
  final String? medicationTime;

  TaskItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.time,
    this.isCompleted = false,
    required this.icon,
    required this.color,
    this.medicationId,
    this.medicationTime,
  });
}