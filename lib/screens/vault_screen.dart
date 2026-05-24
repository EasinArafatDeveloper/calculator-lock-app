import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';
import 'package:calculator_lock/providers/vault_provider.dart';
import 'package:path/path.dart' as p;

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  bool _isSelectMode = false;
  List<String> _selectedFilePaths = [];

  @override
  void initState() {
    super.initState();
    // Load files when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<VaultProvider>(context, listen: false).loadLockedFiles();
    });
  }

  void _bulkUnlock(VaultProvider provider) async {
    if (_selectedFilePaths.isEmpty) return;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(
        child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
      ),
    );

    final filesToUnlock = _selectedFilePaths.map((path) => File(path)).toList();
    final count = await provider.unlockMultipleFiles(filesToUnlock);
    
    if (mounted) {
      Navigator.pop(context); // Close loading dialog
      setState(() {
        _isSelectMode = false;
        _selectedFilePaths.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count files restored to gallery successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _bulkDelete(VaultProvider provider) async {
    if (_selectedFilePaths.isEmpty) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E24),
          title: const Text('Delete Permanently', style: TextStyle(color: Colors.white)),
          content: Text(
            'Are you sure you want to permanently delete these ${_selectedFilePaths.length} files? This action cannot be undone.',
            style: const TextStyle(color: Colors.grey),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext); // Close dialog
                
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (c) => const Center(
                    child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
                  ),
                );

                final filesToDelete = _selectedFilePaths.map((path) => File(path)).toList();
                final count = await provider.deleteMultipleFilesPermanently(filesToDelete);
                
                if (mounted) {
                  Navigator.pop(context); // Close loading
                  setState(() {
                    _isSelectMode = false;
                    _selectedFilePaths.clear();
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$count files deleted permanently.'),
                      backgroundColor: Colors.grey,
                    ),
                  );
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );
  }

  // Opens a custom bottom sheet photo picker using photo_manager
  void _openGalleryPicker(BuildContext context, VaultProvider provider) async {
    // 1. Fetch recent assets from the gallery
    List<AssetPathEntity> albums = await PhotoManager.getAssetPathList(
      type: RequestType.image | RequestType.video,
      onlyAll: true,
    );

    if (albums.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No photos or videos found in gallery.')),
        );
      }
      return;
    }

    // Get the first 100 recent assets
    List<AssetEntity> assets = await albums[0].getAssetListPaged(page: 0, size: 100);

    if (!context.mounted) return;

    // Show the custom photo picker bottom sheet with multi-select support
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E24),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      builder: (bottomSheetContext) {
        List<AssetEntity> selectedAssets = [];

        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.8,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        selectedAssets.isEmpty
                            ? 'Select to Hide'
                            : '${selectedAssets.length} Selected',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(bottomSheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tap items to select, then click the button below to encrypt and move them to the vault.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  
                  // Assets Grid
                  Expanded(
                    child: GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: assets.length,
                      itemBuilder: (gridContext, index) {
                        final asset = assets[index];
                        final isSelected = selectedAssets.contains(asset);

                        return GestureDetector(
                          onTap: () {
                            setSheetState(() {
                              if (isSelected) {
                                selectedAssets.remove(asset);
                              } else {
                                selectedAssets.add(asset);
                              }
                            });
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // Thumbnail
                                AssetEntityImage(
                                  asset,
                                  isOriginal: false,
                                  thumbnailSize: const ThumbnailSize.square(200),
                                  fit: BoxFit.cover,
                                ),
                                // Selection overlay
                                if (isSelected)
                                  Container(
                                    color: Colors.black.withOpacity(0.5),
                                    child: const Icon(
                                      Icons.check_circle,
                                      color: Colors.greenAccent,
                                      size: 36,
                                    ),
                                  ),
                                // Video Icon Overlay (only if not selected)
                                if (asset.type == AssetType.video && !isSelected)
                                  Container(
                                    color: Colors.black.withOpacity(0.3),
                                    child: const Icon(
                                      Icons.play_circle_outline,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  
                  // Action Button at the bottom
                  if (selectedAssets.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final List<AssetEntity> targets = List.from(selectedAssets);
                            // Close sheet
                            Navigator.pop(bottomSheetContext);
                            
                            // Show loading indicator
                            showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (c) => const Center(
                                child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
                              ),
                            );
                            
                            final int lockedCount = await provider.lockMultipleAssets(targets);
                            
                            if (context.mounted) {
                              Navigator.pop(context); // Close loading dialog
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('$lockedCount files locked and hidden successfully!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.lock, color: Colors.white),
                          label: Text(
                            'Hide ${selectedAssets.length} Files',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurpleAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = const Color(0xFF121214);
    final cardColor = const Color(0xFF1E1E24);
    final primaryColor = Colors.deepPurpleAccent;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0,
        leading: _isSelectMode
            ? IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () {
                  setState(() {
                    _isSelectMode = false;
                    _selectedFilePaths.clear();
                  });
                },
              )
            : null,
        title: _isSelectMode
            ? Text(
                '${_selectedFilePaths.length} Selected',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              )
            : Row(
                children: [
                  Icon(Icons.lock, color: primaryColor),
                  const SizedBox(width: 12),
                  const Text(
                    'Secret Vault',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
        actions: _isSelectMode
            ? [
                Consumer<VaultProvider>(
                  builder: (context, provider, child) {
                    return IconButton(
                      icon: const Icon(Icons.lock_open, color: Colors.greenAccent),
                      onPressed: () => _bulkUnlock(provider),
                    );
                  },
                ),
                Consumer<VaultProvider>(
                  builder: (context, provider, child) {
                    return IconButton(
                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                      onPressed: () => _bulkDelete(provider),
                    );
                  },
                ),
              ]
            : [
                IconButton(
                  icon: const Icon(Icons.exit_to_app, color: Colors.white),
                  onPressed: () => Navigator.pop(context), // Lock back to calculator
                )
              ],
      ),
      body: Consumer<VaultProvider>(
        builder: (context, provider, child) {
          // 1. Permission Not Granted state
          if (!provider.hasPermission) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.security, size: 80, color: Colors.grey[700]),
                    const SizedBox(height: 24),
                    const Text(
                      'Access Permission Required',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'To lock and hide media files, this app requires access to your phone gallery.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 32),
                    provider.isLoading
                        ? const CircularProgressIndicator(color: Colors.deepPurpleAccent)
                        : ElevatedButton.icon(
                            onPressed: () => provider.requestPermission(),
                            icon: const Icon(Icons.vpn_key),
                            label: const Text('Grant Access'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                  ],
                ),
              ),
            );
          }

          // 2. Loading state
          if (provider.isLoading && provider.lockedFiles.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
            );
          }

          // 3. Vault Empty state
          if (provider.lockedFiles.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey[800]),
                  const SizedBox(height: 16),
                  Text(
                    'Vault is Empty',
                    style: TextStyle(fontSize: 18, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Click "+" to add and hide photos/videos.',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          // 4. Vault Grid view
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: provider.lockedFiles.length,
            itemBuilder: (context, index) {
              final fileSystemEntity = provider.lockedFiles[index];
              final file = File(fileSystemEntity.path);
              final String name = p.basename(file.path);
              final isVideo = name.toLowerCase().endsWith('.mp4') || name.toLowerCase().endsWith('.mkv') || name.toLowerCase().endsWith('.mov');

              final isSelected = _selectedFilePaths.contains(file.path);

              return GestureDetector(
                onTap: () {
                  if (_isSelectMode) {
                    setState(() {
                      if (isSelected) {
                        _selectedFilePaths.remove(file.path);
                        if (_selectedFilePaths.isEmpty) {
                          _isSelectMode = false;
                        }
                      } else {
                        _selectedFilePaths.add(file.path);
                      }
                    });
                  } else {
                    _openFullscreenFile(context, file, isVideo, provider);
                  }
                },
                onLongPress: () {
                  if (!_isSelectMode) {
                    setState(() {
                      _isSelectMode = true;
                      _selectedFilePaths.add(file.path);
                    });
                  }
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Private File Image
                      isVideo
                          ? Container(
                              color: Colors.black87,
                              child: const Icon(Icons.video_library, color: Colors.white54, size: 40),
                            )
                          : Image.file(
                              file,
                              fit: BoxFit.cover,
                              cacheWidth: 300,
                              cacheHeight: 300,
                              errorBuilder: (context, error, stackTrace) => Container(
                                color: Colors.grey[900],
                                child: const Icon(Icons.broken_image, color: Colors.white24),
                              ),
                            ),
                      // Video Icon Overlay
                      if (isVideo && !isSelected)
                        const Positioned(
                          bottom: 8,
                          right: 8,
                          child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 24),
                        ),
                      // Selection checkbox overlay
                      if (isSelected)
                        Container(
                          color: Colors.black.withOpacity(0.5),
                          child: const Icon(
                            Icons.check_circle,
                            color: Colors.greenAccent,
                            size: 36,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: Consumer<VaultProvider>(
        builder: (context, provider, child) {
          if (!provider.hasPermission || _isSelectMode) return const SizedBox.shrink();
          return FloatingActionButton(
            onPressed: () => _openGalleryPicker(context, provider),
            backgroundColor: primaryColor,
            child: const Icon(Icons.add, color: Colors.white, size: 30),
          );
        },
      ),
    );
  }

  // Opens fullscreen viewer with unlock & delete actions
  void _openFullscreenFile(BuildContext context, File file, bool isVideo, VaultProvider provider) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) {
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              iconTheme: const IconThemeData(color: Colors.white),
              title: Text(
                p.basename(file.path).split('_').last,
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
            body: Column(
              children: [
                // Media Viewer
                Expanded(
                  child: Center(
                    child: isVideo
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.video_library, color: Colors.white54, size: 100),
                              const SizedBox(height: 16),
                              Text(
                                p.basename(file.path).split('_').last,
                                style: const TextStyle(color: Colors.white, fontSize: 16),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Video is protected inside vault.',
                                style: TextStyle(color: Colors.grey, fontSize: 12),
                              )
                            ],
                          )
                        : Image.file(file),
                  ),
                ),
                
                // Actions Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  color: Colors.grey[950],
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Unlock / Restore Button
                      ElevatedButton.icon(
                        onPressed: () async {
                          // Show loading indicator
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (c) => const Center(
                              child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
                            ),
                          );

                          final success = await provider.unlockFile(file);
                          
                          if (context.mounted) {
                            Navigator.pop(context); // Close loading dialog
                            if (success) {
                              Navigator.pop(context); // Close fullscreen viewer
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('File restored to gallery successfully!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Failed to restore file.'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.lock_open),
                        label: const Text('Unlock'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                      ),

                      // Delete Permanently Button
                      ElevatedButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (dialogContext) {
                              return AlertDialog(
                                backgroundColor: const Color(0xFF1E1E24),
                                title: const Text('Delete Permanently', style: TextStyle(color: Colors.white)),
                                content: const Text(
                                  'Are you sure you want to permanently delete this file? This action cannot be undone.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dialogContext),
                                    child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      Navigator.pop(dialogContext); // Close dialog
                                      
                                      final success = await provider.deleteFilePermanently(file);
                                      if (success && context.mounted) {
                                        Navigator.pop(context); // Close fullscreen viewer
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('File deleted permanently.'),
                                            backgroundColor: Colors.grey,
                                          ),
                                        );
                                      }
                                    },
                                    child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                        icon: const Icon(Icons.delete_forever),
                        label: const Text('Delete'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
