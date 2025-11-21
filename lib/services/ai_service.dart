import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/todo.dart';

class AiService {
  late GenerativeModel _model;
  final String _apiKey = 'YOUR_GOOGLE_API_KEY'; // Replace with actual key

  AiService() {
    _model = GenerativeModel(
      model: 'gemini-pro',
      apiKey: _apiKey,
    );
  }

  Future<List<Task>> extractTasksFromVoice(String voiceText) async {
    try {
      final prompt = '''
You are a task extraction AI. Extract tasks from the following voice transcription.
For each task, provide:
1. Task title (short and clear)
2. Description (if mentioned)
3. Priority (low, medium, high - default to medium)
4. Days to complete (default to 1 if not mentioned)

Voice transcription: "$voiceText"

Respond in JSON format only, as an array. Example:
[
  {
    "title": "Buy groceries",
    "description": "Milk, eggs, bread",
    "priority": "low",
    "daysToComplete": 1
  }
]

If no tasks are found, return an empty array: []
      ''';

      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);

      if (response.text == null || response.text!.isEmpty) {
        return [];
      }

      // Parse the JSON response
      final jsonString = _extractJson(response.text!);
      final jsonArray = parseJsonArray(jsonString);

      return jsonArray
          .map((json) => Task(
                title: json['title'] ?? 'Untitled Task',
                description: json['description'] ?? '',
                priority: _normalizePriority(json['priority'] ?? 'medium'),
                daysToComplete: json['daysToComplete'] ?? 1,
              ))
          .toList();
    } catch (e) {
      print('Error extracting tasks: $e');
      return [];
    }
  }

  String _extractJson(String text) {
    final startIndex = text.indexOf('[');
    final endIndex = text.lastIndexOf(']');

    if (startIndex != -1 && endIndex != -1) {
      return text.substring(startIndex, endIndex + 1);
    }
    return '[]';
  }

  List<Map<String, dynamic>> parseJsonArray(String jsonString) {
    try {
      // Simple JSON parsing - you might want to use a proper JSON library
      final list = <Map<String, dynamic>>[];

      // Remove brackets and split by object
      final content = jsonString.replaceAll('[', '').replaceAll(']', '').trim();
      if (content.isEmpty) return list;

      // This is a simplified parser - for production, use json.decode()
      final objects = _splitJsonObjects(content);

      for (var obj in objects) {
        final map = _parseJsonObject(obj);
        if (map.isNotEmpty) {
          list.add(map);
        }
      }

      return list;
    } catch (e) {
      print('JSON parsing error: $e');
      return [];
    }
  }

  List<String> _splitJsonObjects(String content) {
    final objects = <String>[];
    int braceCount = 0;
    int startIndex = 0;

    for (int i = 0; i < content.length; i++) {
      if (content[i] == '{') {
        if (braceCount == 0) startIndex = i;
        braceCount++;
      } else if (content[i] == '}') {
        braceCount--;
        if (braceCount == 0) {
          objects.add(content.substring(startIndex, i + 1));
        }
      }
    }

    return objects;
  }

  Map<String, dynamic> _parseJsonObject(String jsonObj) {
    try {
      final map = <String, dynamic>{};

      final titleMatch = RegExp(r'"title"\s*:\s*"([^"]*)"').firstMatch(jsonObj);
      if (titleMatch != null) map['title'] = titleMatch.group(1);

      final descMatch =
          RegExp(r'"description"\s*:\s*"([^"]*)"').firstMatch(jsonObj);
      if (descMatch != null) map['description'] = descMatch.group(1);

      final priorityMatch =
          RegExp(r'"priority"\s*:\s*"([^"]*)"').firstMatch(jsonObj);
      if (priorityMatch != null) map['priority'] = priorityMatch.group(1);

      final daysMatch =
          RegExp(r'"daysToComplete"\s*:\s*(\d+)').firstMatch(jsonObj);
      if (daysMatch != null) map['daysToComplete'] = int.parse(daysMatch.group(1)!);

      return map;
    } catch (e) {
      print('Object parsing error: $e');
      return {};
    }
  }

  String _normalizePriority(String priority) {
    final lower = priority.toLowerCase();
    if (lower.contains('high')) return 'high';
    if (lower.contains('low')) return 'low';
    return 'medium';
  }
}

class Task {
  final String title;
  final String description;
  final String priority;
  final int daysToComplete;

  Task({
    required this.title,
    this.description = '',
    this.priority = 'medium',
    this.daysToComplete = 1,
  });
}
