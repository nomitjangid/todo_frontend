import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import '../models/todo.dart';
import '../services/todo_database.dart';
import '../widgets/todo_card.dart';
import '../widgets/todo_dialog.dart';
import '../widgets/voice_recording_button.dart';

class TodoListPage extends StatefulWidget {
  const TodoListPage({super.key});

  @override
  State<TodoListPage> createState() => _TodoListPageState();
}

class _TodoListPageState extends State<TodoListPage> with TickerProviderStateMixin {
  late TodoDatabase _database;
  List<Todo> _todos = [];
  String _filterType = 'all';
  String _sortBy = 'dueDate';
  late AnimationController _fabAnimationController;

  @override
  void initState() {
    super.initState();
    _database = TodoDatabase();
    _fabAnimationController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _loadTodos();
  }

  Future<void> _requestMicrophonePermission() async {
    try {
      final status = await Permission.microphone.request();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Microphone permission: $status')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Permission request failed: $e')),
      );
    }
  }

  @override
  void dispose() {
    _fabAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadTodos() async {
    final todos = await _database.getTodos();
    setState(() {
      _todos = todos;
      _sortTodos();
    });
  }

  void _sortTodos() {
    if (_sortBy == 'priority') {
      const priorityOrder = {'high': 0, 'medium': 1, 'low': 2};
      _todos.sort((a, b) => priorityOrder[a.priority]!.compareTo(priorityOrder[b.priority]!));
    } else {
      _todos.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    }
  }

  List<Todo> get _filteredTodos {
    switch (_filterType) {
      case 'active':
        return _todos.where((todo) => !todo.isCompleted).toList();
      case 'completed':
        return _todos.where((todo) => todo.isCompleted).toList();
      default:
        return _todos;
    }
  }

  Future<void> _toggleTodo(Todo todo) async {
    final updated = todo.copyWith(isCompleted: !todo.isCompleted);
    await _database.updateTodo(updated);
    _loadTodos();
  }

  Future<void> _deleteTodo(int id) async {
    await _database.deleteTodo(id);
    _loadTodos();
  }

  void _showAddTodoDialog() {
    showDialog(
      context: context,
      builder: (context) => TodoDialog(
        onSave: (title, description, dueDate, priority) async {
          final todo = Todo(
            title: title,
            description: description,
            dueDate: dueDate,
            priority: priority,
            createdAt: DateTime.now(),
          );
          await _database.insertTodo(todo);
          _loadTodos();
          if (mounted) Navigator.pop(context);
        },
      ),
    );
  }

  void _showEditTodoDialog(Todo todo) {
    showDialog(
      context: context,
      builder: (context) => TodoDialog(
        todo: todo,
        onSave: (title, description, dueDate, priority) async {
          final updated = todo.copyWith(
            title: title,
            description: description,
            dueDate: dueDate,
            priority: priority,
          );
          await _database.updateTodo(updated);
          _loadTodos();
          if (mounted) Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTodos;
    final completed = _todos.where((t) => t.isCompleted).length;
    final total = _todos.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(100),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(24),
              bottomRight: Radius.circular(24),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'TaskFlow',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      // Visible request-permission button for real-device testing
                      IconButton(
                        onPressed: _requestMicrophonePermission,
                        icon: const Icon(Icons.mic, color: Colors.white),
                        tooltip: 'Request Microphone',
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Keep your tasks organized',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Stats Card
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.blue.shade400,
                    Colors.blue.shade600,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatColumn('Total', total.toString(), Colors.white),
                    Container(
                      width: 1,
                      height: 50,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildStatColumn('Done', completed.toString(), Colors.white),
                    Container(
                      width: 1,
                      height: 50,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildStatColumn(
                      'Left',
                      (total - completed).toString(),
                      Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Filter & Sort Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('All', _filterType == 'all', () {
                    setState(() => _filterType = 'all');
                  }),
                  const SizedBox(width: 10),
                  _buildFilterChip('Active', _filterType == 'active', () {
                    setState(() => _filterType = 'active');
                  }),
                  const SizedBox(width: 10),
                  _buildFilterChip('Completed', _filterType == 'completed', () {
                    setState(() => _filterType = 'completed');
                  }),
                  const SizedBox(width: 20),
                  _buildSortChip('Date', _sortBy == 'dueDate', () {
                    setState(() => _sortBy = 'dueDate');
                    _sortTodos();
                  }),
                  const SizedBox(width: 10),
                  _buildSortChip('Priority', _sortBy == 'priority', () {
                    setState(() => _sortBy = 'priority');
                    _sortTodos();
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
            // Voice Recording Button
            VoiceRecordingButton(
              onTasksExtracted: (todos) async {
                for (var todo in todos) {
                  await _database.insertTodo(todo);
                }
                _loadTodos();
              },
            ),
            const SizedBox(height: 16),
          // Todo List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.check_circle_outline,
                            size: 40,
                            color: const Color(0xFF6366F1),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _filterType == 'completed'
                              ? 'No completed tasks yet'
                              : _filterType == 'active'
                                  ? 'No active tasks'
                                  : 'No tasks yet',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add a task to get started!',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final todo = filtered[index];
                      return TodoCard(
                        todo: todo,
                        onToggle: () => _toggleTodo(todo),
                        onEdit: () => _showEditTodoDialog(todo),
                        onDelete: () => _deleteTodo(todo.id!),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: ScaleTransition(
        scale: Tween<double>(begin: 0.8, end: 1.0).animate(
          CurvedAnimation(parent: _fabAnimationController, curve: Curves.elasticOut),
        ),
        child: FloatingActionButton(
          elevation: 8,
          onPressed: () {
            _fabAnimationController.forward(from: 0.0);
            _showAddTodoDialog();
          },
          backgroundColor: const Color(0xFF6366F1),
          child: const Icon(Icons.add, size: 28),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color textColor) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: textColor.withOpacity(0.8),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF6366F1) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? const Color(0xFF6366F1) : Colors.grey[300]!,
            width: 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Colors.grey[700],
          ),
        ),
      ),
    );
  }

  Widget _buildSortChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? Colors.grey[200] : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Colors.grey[400]! : Colors.grey[300]!,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check : Icons.sort,
              size: 14,
              color: selected ? const Color(0xFF6366F1) : Colors.grey[600],
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: selected ? const Color(0xFF6366F1) : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
