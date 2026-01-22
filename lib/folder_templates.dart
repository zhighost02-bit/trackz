import 'package:flutter/foundation.dart';

@immutable
class FolderTemplateNode {
  final String name;
  final List<FolderTemplateNode> children;

  const FolderTemplateNode(this.name, {this.children = const <FolderTemplateNode>[]});
}

@immutable
class FolderTemplate {
  final String id;
  final String title;
  final String description;
  final List<FolderTemplateNode> roots;

  const FolderTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.roots,
  });
}

class FolderTemplates {
  static const FolderTemplate medicalStudent = FolderTemplate(
    id: 'medical_student',
    title: 'Medical Student',
    description: 'Pre-built structure for medicine, surgery, pediatrics, OB/GYN, etc.',
    roots: <FolderTemplateNode>[
      FolderTemplateNode(
        'Pediatrics',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Neonatology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Newborn Assessment'),
              FolderTemplateNode('Neonatal Jaundice'),
              FolderTemplateNode('Neonatal Sepsis'),
              FolderTemplateNode('Respiratory Distress Syndrome'),
            ],
          ),
          FolderTemplateNode(
            'Growth & Development',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Milestones'),
              FolderTemplateNode('Failure to Thrive'),
            ],
          ),
          FolderTemplateNode(
            'Pediatric Infections',
            children: <FolderTemplateNode>[
              FolderTemplateNode('URTI / LRTI'),
              FolderTemplateNode('Gastroenteritis'),
              FolderTemplateNode('Meningitis'),
            ],
          ),
          FolderTemplateNode(
            'Pediatric Emergencies',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Febrile Seizures'),
              FolderTemplateNode('Dehydration'),
              FolderTemplateNode('Anaphylaxis'),
            ],
          ),
          FolderTemplateNode(
            'Pediatric Cardiology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Congenital Heart Disease'),
              FolderTemplateNode('Murmurs'),
            ],
          ),
          FolderTemplateNode(
            'Pediatric Hematology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Anemia'),
              FolderTemplateNode('Bleeding Disorders'),
            ],
          ),
        ],
      ),
      FolderTemplateNode(
        'OB / GYN',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Obstetrics',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Antenatal Care',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('First Trimester'),
                  FolderTemplateNode('Second Trimester'),
                  FolderTemplateNode('Third Trimester'),
                ],
              ),
              FolderTemplateNode(
                'High-Risk Pregnancy',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Gestational Diabetes'),
                  FolderTemplateNode('Pre-eclampsia'),
                ],
              ),
              FolderTemplateNode(
                'Labor & Delivery',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Normal Labor'),
                  FolderTemplateNode('Complications'),
                ],
              ),
              FolderTemplateNode('Postpartum Care'),
            ],
          ),
          FolderTemplateNode(
            'Gynecology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Menstrual Disorders'),
              FolderTemplateNode('Contraception'),
              FolderTemplateNode('Infertility'),
              FolderTemplateNode('Gynecologic Infections'),
              FolderTemplateNode('Gynecologic Oncology'),
            ],
          ),
        ],
      ),
      FolderTemplateNode(
        'Psychiatry',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Mood Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Depression'),
              FolderTemplateNode('Bipolar Disorder'),
            ],
          ),
          FolderTemplateNode(
            'Anxiety Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('GAD'),
              FolderTemplateNode('Panic Disorder'),
              FolderTemplateNode('Phobias'),
            ],
          ),
          FolderTemplateNode(
            'Psychotic Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Schizophrenia'),
              FolderTemplateNode('Acute Psychosis'),
            ],
          ),
          FolderTemplateNode(
            'Substance Use Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Alcohol'),
              FolderTemplateNode('Opioids'),
              FolderTemplateNode('Stimulants'),
            ],
          ),
          FolderTemplateNode('Child & Adolescent Psychiatry'),
          FolderTemplateNode(
            'Emergency Psychiatry',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Suicidal Ideation'),
              FolderTemplateNode('Acute Agitation'),
            ],
          ),
        ],
      ),
      FolderTemplateNode(
        'Internal Medicine',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Cardiology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Hypertension'),
              FolderTemplateNode('Ischemic Heart Disease'),
              FolderTemplateNode('Heart Failure'),
              FolderTemplateNode('Arrhythmias'),
            ],
          ),
          FolderTemplateNode(
            'Pulmonology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Asthma'),
              FolderTemplateNode('COPD'),
              FolderTemplateNode('Pneumonia'),
            ],
          ),
          FolderTemplateNode(
            'Gastroenterology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('GERD'),
              FolderTemplateNode('Peptic Ulcer Disease'),
              FolderTemplateNode('Liver Diseases'),
            ],
          ),
          FolderTemplateNode(
            'Nephrology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Acute Kidney Injury'),
              FolderTemplateNode('Chronic Kidney Disease'),
              FolderTemplateNode('Electrolyte Disorders'),
            ],
          ),
          FolderTemplateNode(
            'Endocrinology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Diabetes Mellitus'),
              FolderTemplateNode('Thyroid Disorders'),
              FolderTemplateNode('Adrenal Disorders'),
            ],
          ),
          FolderTemplateNode(
            'Rheumatology',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Rheumatoid Arthritis'),
              FolderTemplateNode('SLE'),
            ],
          ),
        ],
      ),
      FolderTemplateNode(
        'Surgery',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'General Surgery',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Acute Abdomen'),
              FolderTemplateNode('Hernias'),
              FolderTemplateNode('Appendicitis'),
            ],
          ),
          FolderTemplateNode(
            'Trauma Surgery',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Polytrauma'),
              FolderTemplateNode('Head Injury'),
            ],
          ),
          FolderTemplateNode(
            'Vascular Surgery',
            children: <FolderTemplateNode>[
              FolderTemplateNode('DVT'),
              FolderTemplateNode('Peripheral Vascular Disease'),
            ],
          ),
          FolderTemplateNode(
            'GI Surgery',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Bowel Obstruction'),
              FolderTemplateNode('Colorectal Cancer'),
            ],
          ),
          FolderTemplateNode(
            'Post-Op Care',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Complications'),
              FolderTemplateNode('Pain Management'),
            ],
          ),
        ],
      ),
      FolderTemplateNode(
        'ENT',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Ear Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Otitis Media'),
              FolderTemplateNode('Hearing Loss'),
            ],
          ),
          FolderTemplateNode(
            'Nose Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Rhinitis'),
              FolderTemplateNode('Sinusitis'),
            ],
          ),
          FolderTemplateNode(
            'Throat Disorders',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Tonsillitis'),
              FolderTemplateNode('Laryngitis'),
            ],
          ),
          FolderTemplateNode(
            'Head & Neck',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Neck Masses'),
              FolderTemplateNode('Thyroid Swellings'),
            ],
          ),
          FolderTemplateNode(
            'ENT Emergencies',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Epistaxis'),
              FolderTemplateNode('Airway Obstruction'),
            ],
          ),
        ],
      ),
      FolderTemplateNode(
        'Primary Care',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Preventive Medicine',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Vaccination'),
              FolderTemplateNode('Screening'),
            ],
          ),
          FolderTemplateNode(
            'Chronic Disease Management',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Hypertension'),
              FolderTemplateNode('Diabetes'),
            ],
          ),
          FolderTemplateNode(
            'Acute Presentations',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Fever'),
              FolderTemplateNode('Cough'),
              FolderTemplateNode('Pain'),
            ],
          ),
          FolderTemplateNode(
            'Geriatrics',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Falls'),
              FolderTemplateNode('Dementia'),
            ],
          ),
          FolderTemplateNode(
            'Lifestyle Medicine',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Smoking Cessation'),
              FolderTemplateNode('Obesity'),
            ],
          ),
        ],
      ),
    ],
  );

  static const FolderTemplate computerScience = FolderTemplate(
    id: 'computer_science',
    title: 'Computer Science',
    description: 'Comprehensive structure for core CS, algorithms, systems, web/mobile, databases, AI/ML, and interview prep.',
    roots: <FolderTemplateNode>[
      FolderTemplateNode(
        'Computer Science',
        children: <FolderTemplateNode>[
          FolderTemplateNode(
            'Foundations',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Discrete Math',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Logic & Proofs'),
                  FolderTemplateNode('Sets, Relations, Functions'),
                  FolderTemplateNode('Graph Theory'),
                  FolderTemplateNode('Combinatorics'),
                ],
              ),
              FolderTemplateNode(
                'Programming Fundamentals',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Variables & Control Flow'),
                  FolderTemplateNode('Functions'),
                  FolderTemplateNode('OOP'),
                  FolderTemplateNode('Recursion'),
                ],
              ),
              FolderTemplateNode(
                'Complexity Basics',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Big-O'),
                  FolderTemplateNode('Time vs Space'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Data Structures',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Arrays & Strings',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Array Operations'),
                  FolderTemplateNode('String Manipulation'),
                  FolderTemplateNode('Multi-dimensional Arrays'),
                ],
              ),
              FolderTemplateNode(
                'Linked Lists',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Singly Linked'),
                  FolderTemplateNode('Doubly Linked'),
                  FolderTemplateNode('Circular Linked'),
                ],
              ),
              FolderTemplateNode(
                'Stacks & Queues',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Stack Applications'),
                  FolderTemplateNode('Queue Implementations'),
                  FolderTemplateNode('Deque'),
                ],
              ),
              FolderTemplateNode(
                'Hash Tables',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Hash Functions'),
                  FolderTemplateNode('Collision Resolution'),
                  FolderTemplateNode('Applications'),
                ],
              ),
              FolderTemplateNode(
                'Trees',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Binary Trees'),
                  FolderTemplateNode('BST'),
                  FolderTemplateNode('Heaps'),
                  FolderTemplateNode('Tries'),
                ],
              ),
              FolderTemplateNode(
                'Graphs',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Graph Representations'),
                  FolderTemplateNode('BFS / DFS'),
                  FolderTemplateNode('Shortest Path'),
                  FolderTemplateNode('MST'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Algorithms',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Sorting & Searching',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Quick Sort'),
                  FolderTemplateNode('Merge Sort'),
                  FolderTemplateNode('Binary Search'),
                ],
              ),
              FolderTemplateNode(
                'Two Pointers & Sliding Window',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Two Pointers'),
                  FolderTemplateNode('Sliding Window'),
                  FolderTemplateNode('Pattern Matching'),
                ],
              ),
              FolderTemplateNode(
                'Greedy',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Greedy Strategies'),
                  FolderTemplateNode('Activity Selection'),
                  FolderTemplateNode('Huffman Coding'),
                ],
              ),
              FolderTemplateNode(
                'Divide & Conquer',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Binary Search'),
                  FolderTemplateNode('Merge Sort'),
                  FolderTemplateNode('Quick Sort'),
                ],
              ),
              FolderTemplateNode(
                'Dynamic Programming',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Knapsack'),
                  FolderTemplateNode('LIS'),
                  FolderTemplateNode('DP on Trees'),
                  FolderTemplateNode('State Compression'),
                ],
              ),
              FolderTemplateNode(
                'Graph Algorithms',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Dijkstra'),
                  FolderTemplateNode('Bellman-Ford'),
                  FolderTemplateNode('Topological Sort'),
                  FolderTemplateNode('Floyd-Warshall'),
                ],
              ),
              FolderTemplateNode(
                'String Algorithms',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('KMP'),
                  FolderTemplateNode('Rabin-Karp'),
                  FolderTemplateNode('Trie Applications'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Systems',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Operating Systems',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Processes & Threads'),
                  FolderTemplateNode('Scheduling'),
                  FolderTemplateNode('Memory (Paging)'),
                  FolderTemplateNode('Synchronization'),
                ],
              ),
              FolderTemplateNode(
                'Computer Networks',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('TCP/IP'),
                  FolderTemplateNode('HTTP/HTTPS'),
                  FolderTemplateNode('DNS'),
                  FolderTemplateNode('Routing'),
                ],
              ),
              FolderTemplateNode(
                'Databases',
                children: <FolderTemplateNode>[
                  FolderTemplateNode(
                    'SQL Basics',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('SELECT Queries'),
                      FolderTemplateNode('Joins'),
                      FolderTemplateNode('Subqueries'),
                    ],
                  ),
                  FolderTemplateNode(
                    'Indexes',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('B-Tree Indexes'),
                      FolderTemplateNode('Hash Indexes'),
                      FolderTemplateNode('Index Optimization'),
                    ],
                  ),
                  FolderTemplateNode(
                    'Transactions (ACID)',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Transaction Properties'),
                      FolderTemplateNode('Isolation Levels'),
                      FolderTemplateNode('Deadlocks'),
                    ],
                  ),
                  FolderTemplateNode(
                    'Normalization',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('1NF, 2NF, 3NF'),
                      FolderTemplateNode('BCNF'),
                      FolderTemplateNode('Denormalization'),
                    ],
                  ),
                ],
              ),
              FolderTemplateNode(
                'Distributed Systems (Basics)',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Consistency'),
                  FolderTemplateNode('Replication'),
                  FolderTemplateNode('Caching'),
                  FolderTemplateNode('Load Balancing'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Software Engineering',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Git & Version Control',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Basic Git Commands'),
                  FolderTemplateNode('Branching & Merging'),
                  FolderTemplateNode('Remote Repositories'),
                ],
              ),
              FolderTemplateNode(
                'Testing',
                children: <FolderTemplateNode>[
                  FolderTemplateNode(
                    'Unit Tests',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Test Cases'),
                      FolderTemplateNode('Mocking'),
                      FolderTemplateNode('TDD'),
                    ],
                  ),
                  FolderTemplateNode(
                    'Integration Tests',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('API Testing'),
                      FolderTemplateNode('Database Testing'),
                      FolderTemplateNode('End-to-End Testing'),
                    ],
                  ),
                ],
              ),
              FolderTemplateNode(
                'Design Patterns',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Singleton'),
                  FolderTemplateNode('Factory'),
                  FolderTemplateNode('Observer'),
                  FolderTemplateNode('Strategy'),
                ],
              ),
              FolderTemplateNode(
                'Clean Code',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Code Organization'),
                  FolderTemplateNode('Naming Conventions'),
                  FolderTemplateNode('Refactoring'),
                ],
              ),
              FolderTemplateNode(
                'System Design Basics',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Scalability'),
                  FolderTemplateNode('Load Balancing'),
                  FolderTemplateNode('Database Choices'),
                  FolderTemplateNode('Caching Strategies'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Web Development',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Frontend',
                children: <FolderTemplateNode>[
                  FolderTemplateNode(
                    'HTML/CSS',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Semantic HTML'),
                      FolderTemplateNode('CSS Layouts'),
                      FolderTemplateNode('Responsive Design'),
                    ],
                  ),
                  FolderTemplateNode(
                    'JavaScript',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('ES6+ Features'),
                      FolderTemplateNode('Async Programming'),
                      FolderTemplateNode('DOM Manipulation'),
                    ],
                  ),
                  FolderTemplateNode(
                    'React Basics',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Components'),
                      FolderTemplateNode('State Management'),
                      FolderTemplateNode('Hooks'),
                    ],
                  ),
                ],
              ),
              FolderTemplateNode(
                'Backend',
                children: <FolderTemplateNode>[
                  FolderTemplateNode(
                    'REST APIs',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('HTTP Methods'),
                      FolderTemplateNode('API Design'),
                      FolderTemplateNode('Authentication'),
                    ],
                  ),
                  FolderTemplateNode(
                    'Authentication',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('JWT'),
                      FolderTemplateNode('OAuth'),
                      FolderTemplateNode('Session Management'),
                    ],
                  ),
                  FolderTemplateNode(
                    'Middleware',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Request Processing'),
                      FolderTemplateNode('Error Handling'),
                      FolderTemplateNode('Logging'),
                    ],
                  ),
                ],
              ),
              FolderTemplateNode(
                'Deployment',
                children: <FolderTemplateNode>[
                  FolderTemplateNode(
                    'Docker Basics',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Containers'),
                      FolderTemplateNode('Dockerfile'),
                      FolderTemplateNode('Docker Compose'),
                    ],
                  ),
                  FolderTemplateNode(
                    'CI/CD',
                    children: <FolderTemplateNode>[
                      FolderTemplateNode('Continuous Integration'),
                      FolderTemplateNode('Continuous Deployment'),
                      FolderTemplateNode('Pipeline Setup'),
                    ],
                  ),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Mobile Development',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'Flutter',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Widgets'),
                  FolderTemplateNode('State Management'),
                  FolderTemplateNode('Navigation'),
                ],
              ),
              FolderTemplateNode(
                'Android Basics',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Activities & Fragments'),
                  FolderTemplateNode('RecyclerView'),
                  FolderTemplateNode('Intents'),
                ],
              ),
              FolderTemplateNode(
                'iOS Basics',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('ViewControllers'),
                  FolderTemplateNode('Auto Layout'),
                  FolderTemplateNode('Navigation'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'AI / Machine Learning',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'ML Fundamentals',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Supervised vs Unsupervised'),
                  FolderTemplateNode('Overfitting'),
                  FolderTemplateNode('Cross Validation'),
                ],
              ),
              FolderTemplateNode(
                'Models',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Linear Regression'),
                  FolderTemplateNode('Trees'),
                  FolderTemplateNode('Neural Networks'),
                  FolderTemplateNode('SVM'),
                ],
              ),
              FolderTemplateNode(
                'Evaluation',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Precision/Recall'),
                  FolderTemplateNode('ROC-AUC'),
                  FolderTemplateNode('Confusion Matrix'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Interview Prep',
            children: <FolderTemplateNode>[
              FolderTemplateNode(
                'LeetCode Patterns',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Array Patterns'),
                  FolderTemplateNode('Tree Patterns'),
                  FolderTemplateNode('Graph Patterns'),
                  FolderTemplateNode('DP Patterns'),
                ],
              ),
              FolderTemplateNode(
                'Behavioral Questions',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('STAR Method'),
                  FolderTemplateNode('Common Behaviors'),
                  FolderTemplateNode('Company Culture'),
                ],
              ),
              FolderTemplateNode(
                'System Design Questions',
                children: <FolderTemplateNode>[
                  FolderTemplateNode('Design URL Shortener'),
                  FolderTemplateNode('Design Twitter'),
                  FolderTemplateNode('Design WhatsApp'),
                ],
              ),
            ],
          ),
          FolderTemplateNode(
            'Projects',
            children: <FolderTemplateNode>[
              FolderTemplateNode('Portfolio Project 1'),
              FolderTemplateNode('Portfolio Project 2'),
            ],
          ),
        ],
      ),
    ],
  );

  static const List<FolderTemplate> all = <FolderTemplate>[medicalStudent, computerScience];
}
