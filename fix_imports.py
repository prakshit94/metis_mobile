import os
import glob

def main():
    root_dir = '/home/user/metis_mobile/lib'
    for file_path in glob.iglob(root_dir + '/**/*.dart', recursive=True):
        with open(file_path, 'r', encoding='utf-8') as f:
            content = f.read()
        
        if 'package:shop/' in content:
            new_content = content.replace('package:shop/', 'package:metis_mobile/')
            with open(file_path, 'w', encoding='utf-8') as f:
                f.write(new_content)
            print(f"Updated {file_path}")

if __name__ == "__main__":
    main()
