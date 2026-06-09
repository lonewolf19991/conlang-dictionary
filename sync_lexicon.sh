#!/bin/bash

# 1. Pull down any remote changes to prevent merge conflicts
git pull origin master --rebase

# 2. Stage only your text serialization backup file
git add dictionary_backup.json

# 3. Commit with a timestamp so you can review history line-by-line on GitHub
git commit -m "Automated Lexicon Backup: $(date +'%Y-%m-%d %H:%M:%S')"

# 4. Push securely back to your cloud branch tracking repository
git push origin master


