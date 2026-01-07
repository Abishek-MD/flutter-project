// =============================
// pubspec.yaml (important parts)
// =============================
// dependencies:
//   flutter:
//     sdk: flutter
//   flutter_bloc: ^8.1.3
//   dio: ^5.4.0
//   equatable: ^2.0.5

// =============================
// lib/main.dart
// =============================
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'presentation/bloc/user_bloc.dart';
import 'presentation/pages/user_list_page.dart';
import 'data/datasources/user_remote_data_source.dart';
import 'data/repositories/user_repository_impl.dart';
import 'domain/usecases/get_users.dart';
import 'domain/usecases/create_user.dart';
import 'domain/usecases/update_user.dart';
import 'domain/usecases/delete_user.dart';
import 'core/network/dio_client.dart';

void main() {
  final dio = DioClient.instance;
  final dataSource = UserRemoteDataSource(dio);
  final repository = UserRepositoryImpl(dataSource);

  runApp(MyApp(repository));
}

class MyApp extends StatelessWidget {
  final UserRepositoryImpl repository;
  const MyApp(this.repository, {super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BlocProvider(
        create: (_) => UserBloc(
          GetUsers(repository),
          CreateUserUseCase(repository),
          UpdateUserUseCase(repository),
          DeleteUserUseCase(repository),
        )..add(FetchUsers()),
        child: const UserListPage(),
      ),
    );
  }
}

// =============================
// core/network/dio_client.dart
// =============================
import 'package:dio/dio.dart';

class DioClient {
  static final Dio instance = Dio(
    BaseOptions(baseUrl: 'https://reqres.in/api'),
  );
}

// =============================
// domain/entities/user.dart
// =============================
class User {
  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String avatar;

  User({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.avatar,
  });
}

// =============================
// data/models/user_model.dart
// =============================
import '../../domain/entities/user.dart';

class UserModel extends User {
  UserModel({
    required super.id,
    required super.email,
    required super.firstName,
    required super.lastName,
    required super.avatar,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      email: json['email'],
      firstName: json['first_name'],
      lastName: json['last_name'],
      avatar: json['avatar'],
    );
  }
}

// =============================
// data/datasources/user_remote_data_source.dart
// =============================
import 'package:dio/dio.dart';
import '../models/user_model.dart';

class UserRemoteDataSource {
  final Dio dio;
  UserRemoteDataSource(this.dio);

  Future<List<UserModel>> fetchUsers(int page) async {
    final response = await dio.get('/users?page=$page');
    return (response.data['data'] as List)
        .map((e) => UserModel.fromJson(e))
        .toList();
  }

  Future<void> createUser(String name, String job) async {
    await dio.post('/users', data: {'name': name, 'job': job});
  }

  Future<void> updateUser(int id, String name, String job) async {
    await dio.put('/users/$id', data: {'name': name, 'job': job});
  }

  Future<void> deleteUser(int id) async {
    await dio.delete('/users/$id');
  }
}

// =============================
// domain/repositories/user_repository.dart
// =============================
import '../entities/user.dart';

abstract class UserRepository {
  Future<List<User>> getUsers(int page);
  Future<void> createUser(String name, String job);
  Future<void> updateUser(int id, String name, String job);
  Future<void> deleteUser(int id);
}

// =============================
// data/repositories/user_repository_impl.dart
// =============================
import '../../domain/entities/user.dart';
import '../../domain/repositories/user_repository.dart';
import '../datasources/user_remote_data_source.dart';

class UserRepositoryImpl implements UserRepository {
  final UserRemoteDataSource dataSource;
  UserRepositoryImpl(this.dataSource);

  @override
  Future<List<User>> getUsers(int page) => dataSource.fetchUsers(page);

  @override
  Future<void> createUser(String name, String job) =>
      dataSource.createUser(name, job);

  @override
  Future<void> updateUser(int id, String name, String job) =>
      dataSource.updateUser(id, name, job);

  @override
  Future<void> deleteUser(int id) => dataSource.deleteUser(id);
}

// =============================
// presentation/bloc/user_event.dart
// =============================
import 'package:equatable/equatable.dart';

abstract class UserEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class FetchUsers extends UserEvent {}

class CreateUser extends UserEvent {
  final String name, job;
  CreateUser(this.name, this.job);
}

class UpdateUser extends UserEvent {
  final int id;
  final String name, job;
  UpdateUser(this.id, this.name, this.job);
}

class DeleteUser extends UserEvent {
  final int id;
  DeleteUser(this.id);
}

// =============================
// presentation/bloc/user_state.dart
// =============================
import 'package:equatable/equatable.dart';
import '../../domain/entities/user.dart';

abstract class UserState extends Equatable {
  @override
  List<Object?> get props => [];
}

class UserInitial extends UserState {}
class UserLoading extends UserState {}

class UserLoaded extends UserState {
  final List<User> users;
  final bool hasReachedMax;
  UserLoaded(this.users, this.hasReachedMax);
}

class UserError extends UserState {
  final String message;
  UserError(this.message);
}

// =============================
// presentation/bloc/user_bloc.dart
// =============================
import 'package:flutter_bloc/flutter_bloc.dart';
import 'user_event.dart';
import 'user_state.dart';
import '../../domain/usecases/get_users.dart';
import '../../domain/usecases/create_user.dart';
import '../../domain/usecases/update_user.dart';
import '../../domain/usecases/delete_user.dart';

class UserBloc extends Bloc<UserEvent, UserState> {
  int page = 1;
  bool hasReachedMax = false;
  final List users = [];

  final GetUsers getUsers;
  final CreateUserUseCase createUser;
  final UpdateUserUseCase updateUser;
  final DeleteUserUseCase deleteUser;

  UserBloc(this.getUsers, this.createUser, this.updateUser, this.deleteUser)
      : super(UserInitial()) {
    on<FetchUsers>((event, emit) async {
      if (hasReachedMax) return;
      emit(UserLoading());
      try {
        final data = await getUsers(page);
        page++;
        hasReachedMax = data.isEmpty;
        users.addAll(data);
        emit(UserLoaded(List.from(users), hasReachedMax));
      } catch (e) {
        emit(UserError('Failed to load users'));
      }
    });
  }
}

// =============================
// presentation/pages/user_list_page.dart
// =============================
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/user_bloc.dart';
import '../bloc/user_state.dart';

class UserListPage extends StatelessWidget {
  const UserListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      body: BlocBuilder<UserBloc, UserState>(
        builder: (context, state) {
          if (state is UserLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is UserLoaded) {
            return ListView.builder(
              itemCount: state.users.length,
              itemBuilder: (_, i) {
                final user = state.users[i];
                return ListTile(
                  title: Text('${user.firstName} ${user.lastName}'),
                  subtitle: Text(user.email),
                );
              },
            );
          }
          if (state is UserError) {
            return Center(child: Text(state.message));
          }
          return const SizedBox();
        },
      ),
    );
  }
}
