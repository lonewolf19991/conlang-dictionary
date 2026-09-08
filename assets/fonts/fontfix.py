from fontTools.ttLib import TTFont

def patch_font_for_flutter(input_font_path, output_font_path):
    print(f"Loading font: {input_font_path}...")
    font = TTFont(input_font_path)
    
    if 'GSUB' not in font:
        print("Error: The font file does not contain a GSUB (Glyph Substitution) table!")
        return

    gsub = font['GSUB'].table
    
    if not gsub.ScriptList or not gsub.ScriptList.ScriptRecord:
        print("Error: No script records found in GSUB table.")
        return

    existing_scripts = {record.ScriptTag for record in gsub.ScriptList.ScriptRecord}
    print(f"Existing GSUB scripts found: {list(existing_scripts)}")

    # Gather feature indices related to ligatures/alternates
    target_feature_tags = {'liga', 'clig', 'calt', 'ccmp'}
    feature_indices = []
    
    if gsub.FeatureList and gsub.FeatureList.FeatureRecord:
        for idx, f_rec in enumerate(gsub.FeatureList.FeatureRecord):
            if f_rec.FeatureTag in target_feature_tags:
                feature_indices.append(idx)
                print(f"Found feature '{f_rec.FeatureTag}' at index {idx}")

    # Fallback if no standard tags matched explicitly
    if not feature_indices and gsub.FeatureList:
        print("Warning: No standard ligature tags found. Mapping all available features.")
        feature_indices = list(range(len(gsub.FeatureList.FeatureRecord)))

    # Ensure all available script records map these feature indices under DefaultLangSys
    for record in gsub.ScriptList.ScriptRecord:
        script_tag = record.ScriptTag
        if record.Script and record.Script.DefaultLangSys:
            lang_sys = record.Script.DefaultLangSys
            for fi in feature_indices:
                if fi not in lang_sys.FeatureIndex:
                    lang_sys.FeatureIndex.append(fi)
                    print(f"Added feature index {fi} to script '{script_tag}'")
            # Sort indices for clean spec compliance
            lang_sys.FeatureIndex.sort()
            lang_sys.FeatureCount = len(lang_sys.FeatureIndex)

    # Save the patched font
    font.save(output_font_path)
    print(f"Success! Patched font saved to: {output_font_path}")

if __name__ == '__main__':
    input_path = 'undinian.ttf'
    output_path = 'undinian.ttf' 
    patch_font_for_flutter(input_path, output_path)