import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_model.dart';
import '../utils/constants.dart';

class FirestoreException implements Exception {
  final String message;
  FirestoreException(this.message);

  @override
  String toString() => 'FirestoreException: $message';
}

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const Duration _timeout = Duration(seconds: 20);

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(AppConstants.firestoreCollection);

  Stream<List<Task>> watchTasks(String userId) {
    try {
      return _collection
          .where('userId', isEqualTo: userId)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return Task.fromJson(data);
        }).toList();
      });
    } catch (e) {
      throw FirestoreException('Failed to watch tasks: $e');
    }
  }

  Future<List<Task>> fetchTasks(String userId) async {
    try {
      final snapshot = await _collection
          .where('userId', isEqualTo: userId)
          .get()
          .timeout(_timeout);
      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return Task.fromJson(data);
      }).toList();
    } on FirebaseException catch (e) {
      throw FirestoreException(
        e.message ?? 'Failed to fetch tasks (${e.code})',
      );
    } catch (e) {
      throw FirestoreException('Failed to fetch tasks: $e');
    }
  }

  Future<void> addTask(Task task) async {
    try {
      await _collection.doc(task.id).set(task.toJson()).timeout(_timeout);
    } on FirebaseException catch (e) {
      throw FirestoreException(
        e.message ?? 'Failed to add task (${e.code})',
      );
    } catch (e) {
      throw FirestoreException('Failed to add task: $e');
    }
  }

  Future<void> updateTask(Task task) async {
    try {
      await _collection
          .doc(task.id)
          .set(task.toJson(), SetOptions(merge: true))
          .timeout(_timeout);
    } on FirebaseException catch (e) {
      throw FirestoreException(
        e.message ?? 'Failed to update task (${e.code})',
      );
    } catch (e) {
      throw FirestoreException('Failed to update task: $e');
    }
  }

  Future<void> deleteTask(String id) async {
    try {
      await _collection.doc(id).delete().timeout(_timeout);
    } on FirebaseException catch (e) {
      throw FirestoreException(
        e.message ?? 'Failed to delete task (${e.code})',
      );
    } catch (e) {
      throw FirestoreException('Failed to delete task: $e');
    }
  }
}
