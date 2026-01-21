import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class TodoListScreen extends StatefulWidget {
  final String folderName;
  final String folderId;

  const TodoListScreen({
    Key? key,
    required this.folderName,
    required this.folderId,
  }) : super(key: key);

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  List<TodoItem> _todos = [];
  final String _storageKey = 'todos_';

  @override
  void initState() {
    super.initState();
    _loadTodos();
  }

  Future<void> _loadTodos() async {
    final prefs = await SharedPreferences.getInstance();
    final todosJson = prefs.getString('${_storageKey}${widget.folderId}');
    if (todosJson != null) {
      final List<dynamic> todosList = json.decode(todosJson);
      setState(() {
        _todos = todosList.map((json) => TodoItem(
          id: json['id'],
          text: json['text'],
          isCompleted: json['isCompleted'],
        )).toList();
      });
    }
  }

  Future<void> _saveTodos() async {
    final prefs = await SharedPreferences.getInstance();
    final todosJson = json.encode(_todos.map((todo) => {
      'id': todo.id,
      'text': todo.text,
      'isCompleted': todo.isCompleted,
    }).toList());
    await prefs.setString('${_storageKey}${widget.folderId}', todosJson);
  }

  void _addTodo() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add To-Do'),
        content: TextField(
          controller: textController,
          decoration: const InputDecoration(
            hintText: 'Enter task...',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (textController.text.trim().isNotEmpty) {
                setState(() {
                  _todos.add(TodoItem(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    text: textController.text.trim(),
                    isCompleted: false,
                  ));
                });
                _saveTodos(); // Save after adding
                Navigator.pop(context);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _toggleTodo(String id) {
    setState(() {
      final index = _todos.indexWhere((todo) => todo.id == id);
      if (index != -1) {
        _todos[index].isCompleted = !_todos[index].isCompleted;
      }
    });
    _saveTodos(); // Save after toggling
  }

  void _deleteTodo(String id) {
    setState(() {
      _todos.removeWhere((todo) => todo.id == id);
    });
    _saveTodos(); // Save after deleting
  }

  @override
  Widget build(BuildContext context) {
    final folderName = widget.folderName;
    return Scaffold(
      appBar: AppBar(
        title: Text(folderName),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: _todos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.checklist, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'No to-dos yet',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _addTodo,
                    icon: const Icon(Icons.add),
                    label: const Text('Add To-Do'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _todos.length,
              itemBuilder: (context, index) {
                final todo = _todos[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Checkbox(
                      value: todo.isCompleted,
                      onChanged: (_) => _toggleTodo(todo.id),
                    ),
                    title: Text(
                      todo.text,
                      style: TextStyle(
                        decoration: todo.isCompleted ? TextDecoration.lineThrough : TextDecoration.none,
                        color: todo.isCompleted ? Colors.grey : null,
                        fontSize: 16,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () => _deleteTodo(todo.id),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTodo,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class TodoItem {
  final String id;
  final String text;
  bool isCompleted;

  TodoItem({
    required this.id,
    required this.text,
    this.isCompleted = false,
  });
}
