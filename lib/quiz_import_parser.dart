class Question {
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const Question({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

class ParseResult {
  final List<Question> questions;
  final List<String> errors;

  const ParseResult({
    required this.questions,
    required this.errors,
  });
}

ParseResult parseQuizText(String raw) {
  final errors = <String>[];
  final questions = <Question>[];

  // Normalize newlines and trim
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();

  if (normalized.isEmpty) {
    errors.add('No content provided');
    return ParseResult(questions: questions, errors: errors);
  }

  // Split by lines
  final lines = normalized.split('\n');

  int currentIndex = 0;
  while (currentIndex < lines.length) {
    // Find next #number
    if (!lines[currentIndex].startsWith('#')) {
      errors.add('Expected #<number> at line ${currentIndex + 1}: ${lines[currentIndex]}');
      break;
    }

    final header = lines[currentIndex].trim();
    final numberMatch = RegExp(r'#(\d+)').firstMatch(header);
    if (numberMatch == null) {
      errors.add('Invalid question header at line ${currentIndex + 1}: $header');
      break;
    }
    final questionNumber = int.parse(numberMatch.group(1)!);
    currentIndex++;

    // Parse Q:
    String? prompt;
    while (currentIndex < lines.length) {
      final line = lines[currentIndex].trim();
      if (line.startsWith('Q:')) {
        prompt = line.substring(2).trim();
        currentIndex++;
        break;
      } else if (line.startsWith('#') || line.isEmpty) {
        // Skip empty or next question
      } else {
        currentIndex++;
      }
    }
    if (prompt == null) {
      errors.add('#$questionNumber missing Q:');
      continue;
    }

    // Parse options A) B) C) D)
    final options = <String>[];
    while (currentIndex < lines.length && options.length < 4) {
      final line = lines[currentIndex].trim();
      final optionMatch = RegExp(r'^([A-D])\)\s*(.*)$').firstMatch(line);
      if (optionMatch != null) {
        final letter = optionMatch.group(1)!;
        final expectedLetter = String.fromCharCode('A'.codeUnitAt(0) + options.length);
        if (letter != expectedLetter) {
          errors.add('#$questionNumber invalid option letter: $letter (expected $expectedLetter)');
        }
        options.add(optionMatch.group(2)!);
        currentIndex++;
      } else if (line.startsWith('ANS:') || line.startsWith('EXP:') || line.isEmpty) {
        break;
      } else {
        currentIndex++;
      }
    }
    if (options.length != 4) {
      errors.add('#$questionNumber must have exactly 4 options (A, B, C, D)');
      continue;
    }

    // Parse ANS:
    int? correctIndex;
    while (currentIndex < lines.length) {
      final line = lines[currentIndex].trim();
      if (line.startsWith('ANS:')) {
        final ansText = line.substring(4).trim();
        switch (ansText.toUpperCase()) {
          case 'A':
            correctIndex = 0;
            break;
          case 'B':
            correctIndex = 1;
            break;
          case 'C':
            correctIndex = 2;
            break;
          case 'D':
            correctIndex = 3;
            break;
          default:
            errors.add('#$questionNumber invalid ANS: $ansText (must be A, B, C, or D)');
            correctIndex = -1; // invalid
        }
        currentIndex++;
        break;
      } else if (line.startsWith('EXP:') || line.isEmpty) {
        break;
      } else {
        currentIndex++;
      }
    }
    if (correctIndex == null) {
      errors.add('#$questionNumber missing ANS:');
      continue;
    } else if (correctIndex == -1) {
      continue; // error already added
    }

    // Parse EXP:
    String? explanation;
    while (currentIndex < lines.length) {
      final line = lines[currentIndex].trim();
      if (line.startsWith('EXP:')) {
        explanation = line.substring(4).trim();
        currentIndex++;
        break;
      } else if (line.startsWith('#') || line.isEmpty) {
        break;
      } else {
        currentIndex++;
      }
    }
    if (explanation == null) {
      errors.add('#$questionNumber missing EXP:');
      continue;
    }

    // Add question
    questions.add(Question(
      prompt: prompt,
      options: options,
      correctIndex: correctIndex,
      explanation: explanation,
    ));
  }

  return ParseResult(questions: questions, errors: errors);
}
