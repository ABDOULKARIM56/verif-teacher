import 'package:flutter/material.dart';

import '../app_services.dart';
import '../models/models.dart';
import 'student/student_home.dart';
import 'teacher/teacher_home.dart';
import 'technician/technician_home.dart';

/// Redirige chaque utilisateur vers l'espace correspondant à son rôle.
class RoleHome extends StatelessWidget {
  const RoleHome({super.key, required this.services, required this.user});

  final AppServices services;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    switch (user.role) {
      case UserRole.teacher:
        return TeacherHome(services: services, user: user);
      case UserRole.student:
        return StudentHome(services: services, user: user);
      case UserRole.technician:
        return TechnicianHome(services: services, user: user);
    }
  }
}
