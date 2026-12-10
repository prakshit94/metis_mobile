import os
import re

def process_dir(directory):
    for root, dirs, files in os.walk(directory):
        for file in files:
            if file.endswith(".dart"):
                filepath = os.path.join(root, file)
                with open(filepath, 'r') as f:
                    content = f.read()
                
                # The exact string added previously
                bad_leading = 'leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pushNamedAndRemoveUntil(context, "entry_point", (route) => false)),'
                
                if file == "home_screen.dart":
                    # Remove the leading entirely, and the newline + indent before it
                    content = re.sub(r'\s*leading: IconButton\(icon: const Icon\(Icons\.arrow_back\), onPressed: \(\) => Navigator\.pushNamedAndRemoveUntil\(context, "entry_point", \(route\) => false\)\),', '', content)
                else:
                    # Replace with navigation to MainScreen
                    good_leading = "leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const MainScreen()), (route) => false)),"
                    content = content.replace(bad_leading, good_leading)
                    
                    # Ensure MainScreen is imported
                    if good_leading in content and 'import \'package:metis_mobile/main.dart\';' not in content:
                        if 'import \'../main.dart\';' not in content and 'import \'../../main.dart\';' not in content:
                            # Add import at the top
                            content = "import 'package:metis_mobile/main.dart';\n" + content

                with open(filepath, 'w') as f:
                    f.write(content)
                print(f"Processed {filepath}")

process_dir('/home/user/metis_mobile/lib/screens')
