import os
import re

def process_dir(directory):
    for root, dirs, files in os.walk(directory):
        for file in files:
            if file.endswith(".dart"):
                filepath = os.path.join(root, file)
                with open(filepath, 'r') as f:
                    content = f.read()
                
                # Check if file has AppBar or SliverAppBar without leading
                # A simplistic regex: look for AppBar( and if there's no leading: right after or within the AppBar block.
                # Since parsing Dart with regex is hard, let's just do a simple string replace for AppBar(
                
                new_content = re.sub(r'AppBar\(\s*title:', r'AppBar(\n        leading: const BackButton(),\n        title:', content)
                new_content = re.sub(r'SliverAppBar\(\s*pinned:', r'SliverAppBar(\n        leading: const BackButton(),\n        pinned:', new_content)
                new_content = re.sub(r'AppBar\(\s*elevation:', r'AppBar(\n        leading: const BackButton(),\n        elevation:', new_content)
                new_content = re.sub(r'AppBar\(\s*backgroundColor:', r'AppBar(\n        leading: const BackButton(),\n        backgroundColor:', new_content)
                new_content = re.sub(r'AppBar\(\s*centerTitle:', r'AppBar(\n        leading: const BackButton(),\n        centerTitle:', new_content)
                
                if new_content != content:
                    with open(filepath, 'w') as f:
                        f.write(new_content)
                    print(f"Updated {filepath}")

process_dir('/home/user/metis_mobile/lib/screens')
