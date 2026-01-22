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

  static const List<FolderTemplate> all = <FolderTemplate>[medicalStudent];
}
