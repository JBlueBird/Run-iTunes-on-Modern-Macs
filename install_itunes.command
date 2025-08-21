#!/bin/bash
set +H  # Disable history expansion

echo "Please drag your iTunes 12.8.3 DMG here and press Enter:"
read dmgPath

# Verify DMG exists
if [ ! -f "$dmgPath" ]; then
    echo "Error: DMG path invalid."
    exit 1
fi

# Unmount any previous mounts
hdiutil detach "/Volumes/iTunes" 2>/dev/null
hdiutil detach "/Volumes/iTunes 1" 2>/dev/null

# Mount DMG and get actual mount point
echo "Mounting DMG..."
mountPoint=$(hdiutil attach "$dmgPath" -nobrowse | grep "/Volumes/" | awk '{print $3}')
if [ -z "$mountPoint" ]; then
    echo "Failed to mount DMG"
    exit 1
fi
echo "DMG mounted at $mountPoint"

# Temp folders
tempBase="$HOME/Desktop/iTunesExpand"
tempExpanded="$tempBase/Expanded"
tempXExpand="$HOME/Desktop/iTunesXExpand"
userApps="$HOME/Applications"

# Clean up old temp folders
rm -rf "$tempBase" "$tempXExpand"
mkdir -p "$tempBase" "$tempXExpand" "$userApps"

# Copy Install iTunes.pkg to temp folder
echo "Copying Install iTunes.pkg to temp folder..."
cp "$mountPoint/Install iTunes.pkg" "$tempBase/"

# Expand main Install iTunes.pkg
echo "Expanding Install iTunes.pkg..."
pkgutil --expand-full "$tempBase/Install iTunes.pkg" "$tempExpanded" || { echo "Failed to expand Install iTunes.pkg"; exit 1; }

# Copy Payload directory from iTunesX.pkg
echo "Copying Payload contents from iTunesX.pkg..."
cp -R "$tempExpanded/iTunesX.pkg/Payload/Applications/"* "$tempXExpand/" || { echo "Failed to copy Payload contents"; exit 1; }

# Move iTunes.app to ~/Applications
if [ -d "$tempXExpand/iTunes.app" ]; then
    mv "$tempXExpand/iTunes.app" "$userApps/" || { echo "Failed to move iTunes.app"; exit 1; }
else
    echo "Error: iTunes.app not found in Payload"
    exit 1
fi

# Look for iPodUpdater.framework on the system
#echo "Searching for iPodUpdater.framework on system..."
#systemFramework=$(mdfind "kMDItemFSName == 'iPodUpdater.framework'" | grep -v "SDKs" | head -n 1)

#if [ -n "$systemFramework" ]; then
 #   echo "Found iPodUpdater.framework at: $systemFramework"
 #   # Copy into iTunes.app Frameworks
 #   dest="$HOME/Applications/iTunes.app/Contents/Frameworks/"
 #   mkdir -p "$dest"
 #   rsync -a "$systemFramework/" "$dest/"
 #   echo "iPodUpdater.framework injected into iTunes.app"
#else
 #   echo "iPodUpdater.framework not found on system. iTunes may not launch correctly."
#fi

# Patch Info.plist to avoid conflicts with Music.app
echo "Patching Info.plist..."
plist="$userApps/iTunes.app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString 13.9.9" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion 1399.99" "$plist"

# Refresh Launch Services
touch "$userApps/iTunes.app"

# Unmount DMG
echo "Unmounting DMG..."
hdiutil detach "$mountPoint" || echo "Warning: DMG could not be unmounted"

# Fix permissions and remove quarantine
echo "Fixing permissions and removing quarantine..."
xattr -rc "$HOME/Applications/iTunes.app"
codesign --force --deep --sign - "$HOME/Applications/iTunes.app"
chmod -R +x "$HOME/Applications/iTunes.app/Contents/MacOS/"*

echo "iTunes 12.8.3 installed and patched in ~/Applications!"
open ~/Applications/iTunes.app