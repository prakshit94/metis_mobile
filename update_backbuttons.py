import os

def process_dir(directory):
    for root, dirs, files in os.walk(directory):
        for file in files:
            if file.endswith(".dart"):
                filepath = os.path.join(root, file)
                with open(filepath, 'r') as f:
                    content = f.read()
                
                new_content = content.replace(
                    'leading: const BackButton(),',
                    'leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pushNamedAndRemoveUntil(context, "entry_point", (route) => false)),'
                )
                
                # We need to make sure we import material design icons if not already, but IconButton and Icons.arrow_back are in material.dart which is usually imported.
                # However, Navigator is also in material.dart
                
                if new_content != content:
                    with open(filepath, 'w') as f:
                        f.write(new_content)
                    print(f"Updated {filepath}")

process_dir('/home/user/metis_mobile/lib/screens')
