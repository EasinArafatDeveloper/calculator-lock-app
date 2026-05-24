import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:path/path.dart' as p;

class VaultProvider extends ChangeNotifier {
  List<FileSystemEntity> _lockedFiles = [];
  bool _hasPermission = false;
  bool _isLoading = false;

  List<FileSystemEntity> get lockedFiles => _lockedFiles;
  bool get hasPermission => _hasPermission;
  bool get isLoading => _isLoading;

  // Initialize and load files
  VaultProvider() {
    _checkPermissionState();
  }

  // Check current permission state without requesting
  Future<void> _checkPermissionState() async {
    final PermissionState state = await PhotoManager.requestPermissionExtend();
    _hasPermission = state.isAuth;
    if (_hasPermission) {
      await loadLockedFiles();
    } else {
      notifyListeners();
    }
  }

  // Request storage/gallery permission
  Future<bool> requestPermission() async {
    _isLoading = true;
    notifyListeners();
    
    final PermissionState state = await PhotoManager.requestPermissionExtend();
    _hasPermission = state.isAuth;
    
    _isLoading = false;
    if (_hasPermission) {
      await loadLockedFiles();
    } else {
      notifyListeners();
    }
    return _hasPermission;
  }

  // Load private locked files from app directory asynchronously to prevent UI lag
  Future<void> loadLockedFiles() async {
    _isLoading = true;
    notifyListeners();

    try {
      final directory = await getApplicationDocumentsDirectory();
      final vaultDir = Directory(p.join(directory.path, 'vault'));
      
      if (!await vaultDir.exists()) {
        await vaultDir.create(recursive: true);
      }

      // List files asynchronously
      final List<FileSystemEntity> files = [];
      await for (final entity in vaultDir.list()) {
        files.add(entity);
      }

      // Fetch modification times asynchronously
      final List<MapEntry<FileSystemEntity, DateTime>> fileWithStats = [];
      for (final file in files) {
        final stat = await file.stat();
        fileWithStats.add(MapEntry(file, stat.modified));
      }

      // Sort by modified date (newest first)
      fileWithStats.sort((a, b) => b.value.compareTo(a.value));

      _lockedFiles = fileWithStats.map((e) => e.key).toList();
    } catch (e) {
      debugPrint("Error loading locked files: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Hide/Lock selected asset (copy to private folder, delete original)
  Future<bool> lockAsset(AssetEntity asset) async {
    try {
      final File? file = await asset.file;
      if (file == null) return false;

      final directory = await getApplicationDocumentsDirectory();
      final vaultDir = Directory(p.join(directory.path, 'vault'));
      if (!await vaultDir.exists()) {
        await vaultDir.create(recursive: true);
      }

      // Generate a unique file name in private folder to prevent collision
      final String originalName = asset.title ?? 'file_${DateTime.now().millisecondsSinceEpoch}';
      final String ext = p.extension(originalName).isNotEmpty ? p.extension(originalName) : (asset.type == AssetType.video ? '.mp4' : '.jpg');
      final String uniqueName = 'locked_${DateTime.now().millisecondsSinceEpoch}_${originalName.replaceAll(' ', '_')}';
      final String targetPath = p.join(vaultDir.path, uniqueName);

      // Copy file to app's private directory
      await file.copy(targetPath);

      // Verify the file exists in private storage before deleting original
      if (await File(targetPath).exists()) {
        // Delete original from public gallery (shows OS system confirmation dialog on Android 10+ and iOS)
        final List<String> result = await PhotoManager.editor.deleteWithIds([asset.id]);
        
        // If deletion is successful (or user allowed it)
        if (result.isNotEmpty) {
          await loadLockedFiles();
          return true;
        } else {
          // If user denied deletion, remove the copied private file to avoid duplicates
          await File(targetPath).delete();
        }
      }
    } catch (e) {
      debugPrint("Error locking asset: $e");
    }
    return false;
  }

  // Hide/Lock multiple assets at once (one system delete confirmation dialog)
  Future<int> lockMultipleAssets(List<AssetEntity> assets) async {
    final List<String> successfullyCopiedIds = [];
    final List<String> temporaryCopiedPaths = [];

    try {
      final directory = await getApplicationDocumentsDirectory();
      final vaultDir = Directory(p.join(directory.path, 'vault'));
      if (!await vaultDir.exists()) {
        await vaultDir.create(recursive: true);
      }

      for (final asset in assets) {
        final File? file = await asset.file;
        if (file == null) continue;

        final String originalName = asset.title ?? 'file_${DateTime.now().millisecondsSinceEpoch}';
        final String uniqueName = 'locked_${DateTime.now().millisecondsSinceEpoch}_${originalName.replaceAll(' ', '_')}';
        final String targetPath = p.join(vaultDir.path, uniqueName);

        await file.copy(targetPath);

        if (await File(targetPath).exists()) {
          successfullyCopiedIds.add(asset.id);
          temporaryCopiedPaths.add(targetPath);
        }
      }

      if (successfullyCopiedIds.isNotEmpty) {
        // Request deletion of all assets at once (shows ONLY ONE system confirmation dialog)
        final List<String> deletedIds = await PhotoManager.editor.deleteWithIds(successfullyCopiedIds);

        if (deletedIds.isNotEmpty) {
          // Some or all files were deleted.
          // For any files that were NOT deleted, remove them from private storage
          for (int i = 0; i < successfullyCopiedIds.length; i++) {
            final id = successfullyCopiedIds[i];
            final path = temporaryCopiedPaths[i];
            if (!deletedIds.contains(id)) {
              // User didn't delete this one, delete copied file
              final file = File(path);
              if (await file.exists()) {
                await file.delete();
              }
            }
          }
          await loadLockedFiles();
          return deletedIds.length;
        } else {
          // User denied the entire request, clean up all copied files
          for (final path in temporaryCopiedPaths) {
            final file = File(path);
            if (await file.exists()) {
              await file.delete();
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error locking multiple assets: $e");
    }
    return 0;
  }

  // Restore/Unlock file (copy back to public gallery, delete private)
  Future<bool> unlockFile(File privateFile) async {
    try {
      if (!await privateFile.exists()) return false;

      final String filename = p.basename(privateFile.path);
      // Remove our unique prefix 'locked_timestamp_' if present to restore original name
      String originalName = filename;
      final parts = filename.split('_');
      if (parts.length > 2 && parts[0] == 'locked') {
        originalName = parts.sublist(2).join('_');
      }

      // Check if it is video or image
      final isVideo = originalName.toLowerCase().endsWith('.mp4') || originalName.toLowerCase().endsWith('.mkv') || originalName.toLowerCase().endsWith('.mov');

      AssetEntity? resultEntity;
      if (isVideo) {
        resultEntity = await PhotoManager.editor.saveVideo(privateFile, title: originalName);
      } else {
        resultEntity = await PhotoManager.editor.saveImageWithPath(privateFile.path, title: originalName);
      }

      if (resultEntity != null) {
        // Successfully saved to gallery, now delete private file
        await privateFile.delete();
        await loadLockedFiles();
        return true;
      }
    } catch (e) {
      debugPrint("Error unlocking file: $e");
    }
    return false;
  }

  // Permanently delete file from vault (no restoration)
  Future<bool> deleteFilePermanently(File privateFile) async {
    try {
      if (await privateFile.exists()) {
        await privateFile.delete();
        await loadLockedFiles();
        return true;
      }
    } catch (e) {
      debugPrint("Error deleting file: $e");
    }
    return false;
  }

  // Restore/Unlock multiple files at once
  Future<int> unlockMultipleFiles(List<File> files) async {
    int count = 0;
    for (final file in files) {
      final success = await unlockFile(file);
      if (success) count++;
    }
    return count;
  }

  // Permanently delete multiple files at once
  Future<int> deleteMultipleFilesPermanently(List<File> files) async {
    int count = 0;
    for (final file in files) {
      final success = await deleteFilePermanently(file);
      if (success) count++;
    }
    return count;
  }
}
