import os
import re

def process_dir(directory):
    for root, dirs, files in os.walk(directory):
        for file in files:
            if file.endswith(".dart"):
                filepath = os.path.join(root, file)
                with open(filepath, 'r') as f:
                    content = f.read()
                
                original_content = content
                
                # 1. replace 'color:' with 'colorFilter: ColorFilter.mode(..., BlendMode.srcIn)' for SvgPicture
                # Note: This regex is tricky. Usually SvgPicture.asset("...", color: Color(...))
                # Let's target specific common patterns.
                content = re.sub(r'color:\s*([^,]+)(,\s*|\))', lambda m: f"colorFilter: ColorFilter.mode({m.group(1)}, BlendMode.srcIn){m.group(2)}" if "SvgPicture" in original_content else m.group(0), content)
                # the above might be too greedy. Let's do a simpler approach or skip it since it's just info.
                
                # Actually, flutter dart fix --apply can fix a lot of these automatically!
                pass

process_dir('/home/user/metis_mobile/lib')
