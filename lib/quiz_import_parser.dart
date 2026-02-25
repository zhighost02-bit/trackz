import 'quiz_models.dart';

class ParseResult {
  final List<QuizQuestion> questions;
  final List<String> errors;

  const ParseResult({
    required this.questions,
    required this.errors,
  });
}

ParseResult parseQuizText(String raw) {
  final errors = <String>[];
  final questions = <QuizQuestion>[];

  // Normalize newlines and trim
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();

  if (normalized.isEmpty) {
    errors.add('No content provided');
    return ParseResult(questions: questions, errors: errors);
  }

  // Split into blocks using headers matching ^\s*#(\d+)\s*$
  final headerPattern = RegExp(r'^\s*#(\d+)\s*$');
  final blocks = <String>[];
  final lines = normalized.split('\n');
  
  int startIdx = 0;
  for (int i = 0; i < lines.length; i++) {
    if (headerPattern.hasMatch(lines[i]) && i > startIdx) {
      // Found a new header, save the previous block
      final block = lines.sublist(startIdx, i).join('\n').trim();
      if (block.isNotEmpty) {
        blocks.add(block);
      }
      startIdx = i;
    }
  }
  
  // Add the last block
  if (startIdx < lines.length) {
    final lastBlock = lines.sublist(startIdx).join('\n').trim();
    if (lastBlock.isNotEmpty) {
      blocks.add(lastBlock);
    }
  }

  // Parse each block independently
  for (final block in blocks) {
    final blockLines = block.split('\n');
    if (blockLines.isEmpty) continue;
    
    // Parse header
    final headerLine = blockLines.first.trim();
    final headerMatch = headerPattern.firstMatch(headerLine);
    if (headerMatch == null) {
      errors.add('Invalid question header: $headerLine');
      continue;
    }
    
    final sourceNumber = int.parse(headerMatch.group(1)!);
    final contentLines = blockLines.skip(1).toList();
    
    // Parse the question content
    final question = _parseQuestionBlock(contentLines, sourceNumber, errors);
    if (question != null) {
      questions.add(question);
    }
  }

  return ParseResult(questions: questions, errors: errors);
}

QuizQuestion? _parseQuestionBlock(List<String> lines, int sourceNumber, List<String> errors) {
  String? prompt;
  final options = <String>[];
  int? correctIndex;
  String? explanation;

  int currentIndex = 0;
  
  // Parse Q:
  while (currentIndex < lines.length) {
    final line = lines[currentIndex].trim();
    if (line.startsWith('Q:')) {
      prompt = line.substring(2).trim();
      currentIndex++;
      break;
    } else if (line.isEmpty) {
      currentIndex++;
    } else {
      currentIndex++;
    }
  }
  
  if (prompt == null) {
    errors.add('#$sourceNumber missing Q:');
    return null;
  }

  // Parse options A) B) C) D)
  while (currentIndex < lines.length && options.length < 4) {
    final line = lines[currentIndex].trim();
    final optionMatch = RegExp(r'^([A-D])\)\s*(.*)$').firstMatch(line);
    if (optionMatch != null) {
      final letter = optionMatch.group(1)!;
      final expectedLetter = String.fromCharCode('A'.codeUnitAt(0) + options.length);
      if (letter != expectedLetter) {
        errors.add('#$sourceNumber invalid option letter: $letter (expected $expectedLetter)');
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
    errors.add('#$sourceNumber must have exactly 4 options (A, B, C, D)');
    return null;
  }

  // Parse ANS:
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
          errors.add('#$sourceNumber invalid ANS: $ansText (must be A, B, C, or D)');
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
    errors.add('#$sourceNumber missing ANS:');
    return null;
  } else if (correctIndex == -1) {
    return null; // error already added
  }

  // Parse EXP:
  while (currentIndex < lines.length) {
    final line = lines[currentIndex].trim();
    if (line.startsWith('EXP:')) {
      explanation = line.substring(4).trim();
      currentIndex++;
      break;
    } else if (line.isEmpty) {
      currentIndex++;
    } else {
      currentIndex++;
    }
  }
  
  if (explanation == null) {
    errors.add('#$sourceNumber missing EXP:');
    return null;
  }

  // Create and return the question
  return QuizQuestion(
    prompt: prompt,
    options: options,
    correctIndex: correctIndex,
    explanation: explanation,
  );
}
