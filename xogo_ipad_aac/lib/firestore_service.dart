import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class FirestoreService {

  final CollectionReference tasks =
      FirebaseFirestore.instance.collection('tasks');




  Future<void> deleteTask(String taskId) async {
    try {
      await tasks.doc(taskId).delete();
    } catch (e) {
      print('Error deleting task: $e');
    }
  }

  Future<void> completeTask(String taskId) async {
    try {
      await tasks.doc(taskId).update({'completed': true});
      //await tasks.doc(taskId).delete();
    } catch (e) {
      print('Error completing task: $e');
    }
  }

    Future<void> updateTaskCompletion(String taskId, bool completed) async {
    try {
      await tasks.doc(taskId).update({'completed': completed});
    } catch (e) {
      print('Error updating task completion: $e');
    }
  }

    Future<void> deleteAllCompletedTasks(String clientId) async {
    try {
      final completedTasksSnapshot = await tasks
          .where('uid', isEqualTo: clientId)
          .where('completed', isEqualTo: true)
          .get();

      for (var doc in completedTasksSnapshot.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      print('Error deleting completed tasks: $e');
    }
  }

Future<void> saveTokenToFirestore(String token) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('caretaker_accounts')
            .doc(user.uid)
            .set({
          'fcm_tokens': FieldValue.arrayUnion([token]),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      print('Error saving FCM token: $e');
    }
  }

   Future<void> addTaskForClient(
      String clientId, String category, String task, String notes) async {
    try {
      await tasks.add({
        'category': category,
        'task': task,
        'notes': notes,
        'completed': false,
        'timestamp': DateTime.now(),
        'uid': clientId, // Associate the task with the clientId
      });
    } catch (e) {
      // Handle errors here
      print('Error adding task: $e');
      throw e;
    }
  }
}
