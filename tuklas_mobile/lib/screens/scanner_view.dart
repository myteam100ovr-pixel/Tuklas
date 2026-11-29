import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../picked_file_loader.dart';
import '../theme.dart';
import '../ui.dart';

const scannerPendingExternalActionKey =
    'tuklas.pending_scanner_external_action';

class ScannerView extends StatefulWidget {
  const ScannerView({super.key, required this.onScanComplete, this.onOpenLink});

  final VoidCallback onScanComplete;
  final ValueChanged<String>? onOpenLink;

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView> {
  static const _maximumFileBytes = 10 * 1024 * 1024;

  final GlobalKey _selectedFilesKey = GlobalKey();
  final TextEditingController _goalController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final List<PlatformFile> _selectedFiles = [];
  List<String> _preparingFileNames = const [];
  Map<String, dynamic>? _latestDocument;
  late Future<List<dynamic>> _history;
  bool _consent = false;
  bool _scanning = false;
  bool _preparingFiles = false;
  bool _cancelRequested = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _history = ApiClient.instance.documentScans();
    _recoverCameraCapture();
  }

  @override
  void dispose() {
    _goalController.dispose();
    super.dispose();
  }

  Future<void> _rememberExternalAction(String? action) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (action == null) {
        await preferences.remove(scannerPendingExternalActionKey);
      } else {
        await preferences.setString(scannerPendingExternalActionKey, action);
      }
    } catch (_) {
      // Picker and camera access must keep working if local marker storage fails.
    }
  }

  void _revealSelectedFiles() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final queueContext = _selectedFilesKey.currentContext;
      if (queueContext == null) return;
      unawaited(
        Scrollable.ensureVisible(
          queueContext,
          alignment: 0.25,
          duration: motionController.enabled
              ? Duration.zero
              : const Duration(milliseconds: 180),
        ),
      );
    });
  }

  Future<void> _pickDocument() async {
    setState(() => _error = null);
    FilePickerResult? result;
    await _rememberExternalAction('file');
    try {
      result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'docx', 'jpg', 'jpeg', 'png', 'webp'],
        allowMultiple: true,
        withData: false,
        withReadStream: true,
      );
    } catch (error, stackTrace) {
      debugPrint('Scanner file picker failed: $error\n$stackTrace');
      await _rememberExternalAction(null);
      if (mounted) {
        final denied = _isPermissionDenied(error);
        setState(
          () => _error = denied
              ? tkL10n(context).fileAccessDenied
              : tkL10n(context).couldNotOpenFiles,
        );
        await _recordOutcome(denied ? 'denied' : 'error', 'File picker');
        _showToast(_error!, isError: true);
      }
      return;
    }
    await _rememberExternalAction(null);
    if (!mounted) return;
    if (result == null || result.files.isEmpty) {
      await _recordOutcome('canceled', 'File selection');
      if (!mounted) return;
      _showToast(tkL10n(context).fileSelectionCanceled);
      return;
    }

    final l10n = tkL10n(context);
    setState(() {
      _preparingFiles = true;
      _preparingFileNames = result!.files.map((file) => file.name).toList();
    });
    final preparedFiles = <PlatformFile>[];
    String? preparationError;
    var remainingSlots = 5 - _selectedFiles.length;
    var reachedLimit = false;
    for (final pickedFile in result.files) {
      if (remainingSlots <= 0) {
        reachedLimit = true;
        break;
      }
      if (pickedFile.size > _maximumFileBytes) {
        preparationError ??= l10n.fileOverTenMb(pickedFile.name);
        continue;
      }
      try {
        final file = await loadPickedFile(
          pickedFile,
          maximumBytes: _maximumFileBytes,
        );
        if (file == null) {
          preparationError ??= l10n.fileCouldNotRead(pickedFile.name);
        } else if (file.size > _maximumFileBytes) {
          preparationError ??= l10n.fileOverTenMb(file.name);
        } else {
          final duplicate =
              _selectedFiles.any(
                (selected) =>
                    selected.bytes != null &&
                    file.bytes != null &&
                    listEquals(selected.bytes, file.bytes),
              ) ||
              preparedFiles.any(
                (selected) =>
                    selected.bytes != null &&
                    file.bytes != null &&
                    listEquals(selected.bytes, file.bytes),
              );
          if (!duplicate) {
            preparedFiles.add(file);
            remainingSlots--;
          }
        }
      } on PickedFileTooLargeException {
        preparationError ??= l10n.fileOverTenMb(pickedFile.name);
      } catch (error, stackTrace) {
        debugPrint(
          'Could not read scanner file ${pickedFile.name}: $error\n$stackTrace',
        );
        preparationError ??= l10n.fileCouldNotRead(pickedFile.name);
      }
    }
    if (!mounted) return;
    final addedCount = preparedFiles.length;
    setState(() {
      _preparingFiles = false;
      _preparingFileNames = const [];
      _selectedFiles.addAll(preparedFiles);
      _error =
          preparationError ??
          (reachedLimit ? tkL10n(context).maxFiveScans : null);
    });
    if (addedCount > 0) {
      _revealSelectedFiles();
      _showToast(tkL10n(context).readyToScan);
    } else if (_error != null) {
      _showToast(_error!, isError: true);
    }
  }

  Future<void> _replaceDocument(int index) async {
    setState(() => _error = null);
    await _rememberExternalAction('file');
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'docx', 'jpg', 'jpeg', 'png', 'webp'],
        allowMultiple: false,
        withData: false,
        withReadStream: true,
      );
      await _rememberExternalAction(null);
      if (!mounted || result == null || result.files.isEmpty) return;

      final pickedFile = result.files.first;
      setState(() {
        _preparingFiles = true;
        _preparingFileNames = [pickedFile.name];
      });
      if (pickedFile.size > 10 * 1024 * 1024) {
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = tkL10n(context).fileOverTenMb(pickedFile.name);
        });
        return;
      }
      PlatformFile? loadedFile;
      try {
        loadedFile = await loadPickedFile(
          pickedFile,
          maximumBytes: _maximumFileBytes,
        );
      } on PickedFileTooLargeException {
        if (!mounted) return;
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = tkL10n(context).fileOverTenMb(pickedFile.name);
        });
        return;
      }
      if (!mounted) return;
      if (loadedFile == null) {
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = tkL10n(context).fileCouldNotRead(pickedFile.name);
        });
        return;
      }
      final file = loadedFile;
      if (file.size > _maximumFileBytes) {
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = tkL10n(context).fileOverTenMb(file.name);
        });
        return;
      }
      final duplicate = _selectedFiles.asMap().entries.any(
        (entry) =>
            entry.key != index &&
            entry.value.bytes != null &&
            file.bytes != null &&
            listEquals(entry.value.bytes, file.bytes),
      );
      if (duplicate) {
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = tkL10n(context).fileAlreadyInScanList;
        });
        return;
      }
      setState(() {
        _preparingFiles = false;
        _preparingFileNames = const [];
        if (index < _selectedFiles.length) {
          _selectedFiles[index] = file;
        }
        _error = null;
      });
      _revealSelectedFiles();
      _showToast(tkL10n(context).readyToScan);
    } catch (error, stackTrace) {
      debugPrint('Could not replace scanner file: $error\n$stackTrace');
      await _rememberExternalAction(null);
      if (mounted) {
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = _isPermissionDenied(error)
              ? tkL10n(context).fileAccessDenied
              : tkL10n(context).couldNotOpenFiles;
        });
      }
    }
  }

  Future<void> _useCapturedPhoto(XFile photo, {int? replaceIndex}) async {
    try {
      if (mounted) {
        setState(() {
          _preparingFiles = true;
          _preparingFileNames = [photo.name];
        });
      }
      final bytes = await readBytesWithinLimit(
        photo.openRead(),
        maximumBytes: _maximumFileBytes,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _preparingFiles = false;
        _preparingFileNames = const [];
      });
      if (bytes.isEmpty) {
        setState(() => _error = tkL10n(context).capturedPhotoUnreadable);
        _showToast(_error!, isError: true);
        return;
      }

      var photoAdded = false;
      setState(() {
        if (replaceIndex == null && _selectedFiles.length >= 5) {
          _error = tkL10n(context).maxFiveScans;
          return;
        }
        final isDuplicate = _selectedFiles.indexed.any(
          (entry) =>
              entry.$1 != replaceIndex &&
              entry.$2.bytes != null &&
              listEquals(entry.$2.bytes, bytes),
        );
        if (isDuplicate) {
          _error = tkL10n(context).photoAlreadyInScanList;
          return;
        }
        final capturedFile = PlatformFile(
          name: 'camera-document-${DateTime.now().millisecondsSinceEpoch}.jpg',
          size: bytes.length,
          bytes: bytes,
        );
        if (replaceIndex != null && replaceIndex < _selectedFiles.length) {
          _selectedFiles[replaceIndex] = capturedFile;
        } else {
          _selectedFiles.add(capturedFile);
        }
        _error = null;
        photoAdded = true;
      });
      if (!photoAdded) {
        _showToast(_error ?? tkL10n(context).photoCouldNotAdd, isError: true);
        return;
      }

      _revealSelectedFiles();
      _showToast(
        replaceIndex == null
            ? tkL10n(context).photoAddedReady
            : tkL10n(context).photoAddedReplacement,
      );
    } on PickedFileTooLargeException {
      if (mounted) {
        setState(() {
          _preparingFiles = false;
          _preparingFileNames = const [];
          _error = tkL10n(context).photoOverTenMb;
        });
        _showToast(_error!, isError: true);
      }
    } catch (error, stackTrace) {
      debugPrint('Could not read captured scanner photo: $error\n$stackTrace');
      if (mounted) {
        setState(() => _preparingFiles = false);
        await _recordOutcome('error', photo.name);
        setState(() => _error = tkL10n(context).capturedPhotoUnreadable);
        _showToast(_error!, isError: true);
      }
    }
  }

  Future<void> _takeDocumentPhoto({int? replaceIndex}) async {
    setState(() => _error = null);
    await _rememberExternalAction('camera');
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 80,
        maxWidth: 2048,
        maxHeight: 2880,
      );
      if (photo != null) {
        await _useCapturedPhoto(photo, replaceIndex: replaceIndex);
      } else {
        await _recordOutcome('canceled', 'Camera capture');
        if (!mounted) return;
        _showToast(tkL10n(context).cameraCaptureCanceled);
      }
    } catch (error, stackTrace) {
      debugPrint('Scanner camera failed: $error\n$stackTrace');
      if (mounted) {
        final denied = _isPermissionDenied(error);
        setState(
          () => _error = denied
              ? tkL10n(context).cameraAccessDenied
              : tkL10n(context).cameraCouldNotOpen,
        );
        await _recordOutcome(denied ? 'denied' : 'error', 'Camera');
        _showToast(_error!, isError: true);
      }
    } finally {
      await _rememberExternalAction(null);
    }
  }

  bool _isPermissionDenied(Object error) =>
      error.toString().toLowerCase().contains('denied') ||
      (error is PlatformException &&
          error.code.toLowerCase().contains('permission'));

  Future<void> _recordOutcome(String status, String fileName) async {
    try {
      await ApiClient.instance.reportDocumentScanOutcome(
        status: status,
        fileName: fileName,
      );
    } catch (_) {
      // Keep local feedback visible if notification sync is offline.
    }
  }

  Widget _selectedFileTile(int index) {
    final file = _selectedFiles[index];
    final isImage = RegExp(
      r'\.(jpg|jpeg|png|webp)$',
      caseSensitive: false,
    ).hasMatch(file.name);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: isImage && file.bytes != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                file.bytes!,
                width: 48,
                height: 48,
                cacheWidth: 120,
                cacheHeight: 120,
                fit: BoxFit.cover,
              ),
            )
          : const Icon(Icons.description_outlined),
      title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${(file.size / (1024 * 1024)).toStringAsFixed(1)} MB'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupMenuButton<String>(
            tooltip: tkL10n(context).replaceFile(file.name),
            enabled: !_scanning && !_preparingFiles,
            onSelected: (choice) {
              if (choice == 'camera') {
                _takeDocumentPhoto(replaceIndex: index);
              } else {
                _replaceDocument(index);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'file',
                child: Text(tkL10n(context).chooseReplacementFile),
              ),
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                PopupMenuItem(
                  value: 'camera',
                  child: Text(tkL10n(context).takeReplacementPhoto),
                ),
            ],
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: tkL10n(context).removeFile(file.name),
            onPressed: _scanning || _preparingFiles
                ? null
                : () => setState(() => _selectedFiles.removeAt(index)),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 5),
        backgroundColor: isError ? TkColors.of(context).bad : null,
      ),
    );
  }

  Future<void> _recoverCameraCapture() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    SharedPreferences? preferences;
    String? pendingAction;
    try {
      preferences = await SharedPreferences.getInstance();
      pendingAction = preferences.getString(scannerPendingExternalActionKey);
      final lostData = await _imagePicker.retrieveLostData();
      final files =
          lostData.files ??
          (lostData.file == null ? <XFile>[] : [lostData.file!]);
      if (files.isNotEmpty) {
        for (final file in files) {
          await _useCapturedPhoto(file);
        }
      } else if (pendingAction == 'file' && mounted) {
        setState(() => _error = tkL10n(context).couldNotOpenFiles);
        _showToast(_error!, isError: true);
      } else if (pendingAction == 'camera' && mounted) {
        setState(() => _error = tkL10n(context).previousCameraPhotoNotRestored);
        _showToast(_error!, isError: true);
      }
      if (lostData.exception != null) {
        debugPrint(
          'Could not recover scanner camera photo: ${lostData.exception}',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Scanner picker recovery failed: $error\n$stackTrace');
      if (mounted && pendingAction != null) {
        setState(() {
          _error = pendingAction == 'file'
              ? tkL10n(context).couldNotOpenFiles
              : tkL10n(context).previousCameraPhotoNotRestored;
        });
        _showToast(_error!, isError: true);
      }
    } finally {
      if (preferences != null) {
        try {
          await preferences.remove(scannerPendingExternalActionKey);
        } catch (error, stackTrace) {
          debugPrint(
            'Could not clear scanner picker marker: $error\n$stackTrace',
          );
        }
      }
    }
  }

  Future<void> _scan() async {
    if (_scanning) return;
    if (_selectedFiles.isEmpty) {
      setState(() => _error = tkL10n(context).chooseDocumentFirst);
      return;
    }
    if (!_consent) {
      setState(() => _error = tkL10n(context).agreeBeforeGeminiScan);
      return;
    }

    setState(() {
      _scanning = true;
      _cancelRequested = false;
      _error = null;
      _latestDocument = null;
    });
    final filesToScan = List<PlatformFile>.from(_selectedFiles);
    var scanned = 0;
    var reusedRecentScan = false;
    final failedFiles = <PlatformFile>[];
    String? firstFailure;
    for (var index = 0; index < filesToScan.length; index++) {
      if (_cancelRequested) {
        failedFiles.addAll(filesToScan.skip(index));
        break;
      }
      final file = filesToScan[index];
      try {
        final document = await ApiClient.instance.uploadDocument(
          bytes: file.bytes!,
          filename: file.name,
          goal: _goalController.text,
        );
        if (!mounted) return;
        setState(() {
          _latestDocument = document;
          _selectedFiles.remove(file);
        });
        reusedRecentScan = reusedRecentScan || document['_duplicate'] == true;
        scanned += 1;
      } catch (error) {
        failedFiles.add(file);
        final denied =
            error is ApiException &&
            (error.statusCode == 403 || error.statusCode == 422);
        await _recordOutcome(denied ? 'denied' : 'error', file.name);
        firstFailure ??= error is ApiException
            ? '${file.name}: ${error.message}'
            : '${file.name}: Could not connect to Tuklas. Check your internet connection and try again.';
        if (error is! ApiException || error.statusCode != 422) {
          failedFiles.addAll(filesToScan.skip(index + 1));
          break;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _selectedFiles
        ..clear()
        ..addAll(failedFiles);
      _consent = false;
      if (failedFiles.isEmpty) {
        _goalController.clear();
        _error = tkL10n(context).scanDocumentsCount(scanned);
      } else {
        _error = [
          firstFailure,
          tkL10n(context)
              .scansRemain(scanned, filesToScan.length, failedFiles.length),
        ].whereType<String>().join('\n');
      }
      _history = ApiClient.instance.documentScans();
    });
    if (_cancelRequested && failedFiles.isNotEmpty) {
      await _recordOutcome(
        'canceled',
        tkL10n(context).remainingDocuments(failedFiles.length),
      );
      if (!mounted) return;
      _showToast(tkL10n(context).documentScanCanceled);
    } else if (failedFiles.isNotEmpty) {
      _showToast(tkL10n(context).someScansFailed, isError: true);
    } else if (scanned > 0) {
      _showToast(
        reusedRecentScan
            ? tkL10n(context).duplicateScanReused
            : tkL10n(context).documentsScannedSuccessfully(scanned),
      );
    }
    if (scanned > 0) widget.onScanComplete();
    if (mounted) setState(() => _scanning = false);
  }

  Widget _scanStep(
    BuildContext context,
    int number,
    String title,
    String detail,
  ) {
    final colors = TkColors.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: TkColors.violet.withValues(alpha: .12),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: tkText(
                context,
                size: 12,
                weight: 600,
                color: colors.taskMeta,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: tkText(context, size: 13.5, weight: 500)),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: tkText(
                    context,
                    size: 12,
                    color: colors.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = TkColors.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TkPageHeading(
                  eyebrow: tkL10n(context).scannerEyebrow,
                  title: tkL10n(context).documentScanner,
                ),
                const SizedBox(height: 8),
                Text(
                  tkL10n(context).understandDocumentNextSteps,
                  style: tkText(context, size: 15, color: colors.muted),
                ),
                const SizedBox(height: 18),
                TkCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                    childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    backgroundColor: colors.surface,
                    collapsedBackgroundColor: colors.surface,
                    iconColor: colors.taskMeta,
                    collapsedIconColor: colors.muted,
                    textColor: colors.ink,
                    collapsedTextColor: colors.ink,
                    expansionAnimationStyle: motionController.enabled
                        ? AnimationStyle.noAnimation
                        : null,
                    title: Text(
                      tkL10n(context).howToUseScanner,
                      style: tkText(context, size: 14, weight: 500),
                    ),
                    children: [
                      _scanStep(
                        context,
                        1,
                        tkL10n(context).chooseYourDocument,
                        tkL10n(context).scannerChooseDocumentLong,
                      ),
                      _scanStep(
                        context,
                        2,
                        tkL10n(context).addGoalOptional,
                        tkL10n(context).scannerGoalDescription,
                      ),
                      _scanStep(
                        context,
                        3,
                        tkL10n(context).reviewAndAgree,
                        tkL10n(context).scannerReviewDescription,
                      ),
                      _scanStep(
                        context,
                        4,
                        tkL10n(context).scanReviewNextSteps,
                        tkL10n(context).scannerReviewResultsDescription,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tkL10n(context).geminiAi,
                        style: tkText(context, size: 17, weight: 500),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tkL10n(context).geminiScannerDescription,
                        style: tkText(
                          context,
                          size: 13.5,
                          color: colors.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ExpansionTile(
                        initiallyExpanded: false,
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 8),
                        backgroundColor: colors.surface,
                        collapsedBackgroundColor: colors.surface,
                        iconColor: colors.taskMeta,
                        collapsedIconColor: colors.muted,
                        textColor: colors.ink,
                        collapsedTextColor: colors.ink,
                        expansionAnimationStyle: motionController.enabled
                            ? AnimationStyle.noAnimation
                            : null,
                        title: Text(
                          tkL10n(context).scannerPrivacyDetails,
                          style: tkText(context, size: 13, weight: 500),
                        ),
                        children: [
                          Text(
                            tkL10n(context).scannerPrivacyLong,
                            style: tkText(
                              context,
                              size: 12.5,
                              color: colors.ink2,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.warnBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          tkL10n(context).scannerAiNotice,
                          style: tkText(
                            context,
                            size: 12.5,
                            color: colors.warn,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _scanning || _preparingFiles
                              ? null
                              : _pickDocument,
                          icon: const Icon(Icons.attach_file),
                          label: Text(tkL10n(context).chooseMultipleFiles),
                        ),
                      ),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.android) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _scanning || _preparingFiles
                                ? null
                                : _takeDocumentPhoto,
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: Text(tkL10n(context).takeDocumentPhoto),
                          ),
                        ),
                      ],
                      if (_preparingFiles) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.line),
                          ),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tkL10n(context).pleaseWait,
                                      style: tkText(
                                        context,
                                        size: 13,
                                        weight: 600,
                                      ),
                                    ),
                                    if (_preparingFileNames.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        _preparingFileNames.join(', '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: tkText(
                                          context,
                                          size: 12,
                                          color: colors.muted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_selectedFiles.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          key: _selectedFilesKey,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.fact_check_outlined,
                                      size: 18,
                                      color: colors.taskMeta,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        tkL10n(context).readyToScan,
                                        style: tkText(
                                          context,
                                          size: 13,
                                          weight: 600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${_selectedFiles.length}/5',
                                      style: tkText(
                                        context,
                                        size: 12,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (
                                var index = 0;
                                index < _selectedFiles.length;
                                index++
                              )
                                _selectedFileTile(index),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        tkL10n(context).scanFileLimits,
                        style: tkText(context, size: 12, color: colors.muted),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _goalController,
                        maxLength: 1000,
                        maxLines: 3,
                        minLines: 2,
                        enabled: !_scanning,
                        decoration: InputDecoration(
                          labelText: tkL10n(context).geminiFocusOptional,
                          hintText: tkL10n(context).scannerExamplePrompt,
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_error != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _error!,
                          style: tkText(context, size: 13, color: colors.bad),
                        ),
                      ],
                      if (_selectedFiles.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surface2,
                            border: Border.all(color: colors.line),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.upload_file_outlined,
                                color: colors.taskMeta,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tkL10n(context).chooseYourDocument,
                                      style: tkText(
                                        context,
                                        size: 13,
                                        weight: 500,
                                        color: colors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      tkL10n(context)
                                          .scannerChooseDocumentDescription,
                                      style: tkText(
                                        context,
                                        size: 12,
                                        color: colors.muted,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _consent,
                          onChanged: _scanning
                              ? null
                              : (value) =>
                                    setState(() => _consent = value ?? false),
                          title: Text(
                            tkL10n(context).agreeSendFilesToGemini,
                            style: tkText(context, size: 13, color: colors.ink),
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _scanning ? null : _scan,
                            icon: _scanning
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome),
                            label: Text(
                              _scanning
                                  ? tkL10n(context).scanningDocuments
                                  : tkL10n(
                                      context,
                                    ).scanDocumentCount(_selectedFiles.length),
                            ),
                          ),
                        ),
                      ],
                      if (_scanning) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _cancelRequested
                                ? null
                                : () => setState(() {
                                    _cancelRequested = true;
                                    _error = tkL10n(context)
                                        .cancelingCurrentDocument;
                                  }),
                            child: Text(
                              _cancelRequested
                                  ? tkL10n(context).canceling
                                  : tkL10n(context).cancelRemainingScans,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_latestDocument != null) ...[
                  const SizedBox(height: 16),
                  _analysisCard(
                    context,
                    '${_latestDocument!['original_name'] ?? tkL10n(context).latestScan}',
                    asMap(_latestDocument!['analysis']),
                  ),
                ],
                const SizedBox(height: 16),
                TkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tkL10n(context).yourScans,
                        style: tkText(context, size: 17, weight: 500),
                      ),
                      const SizedBox(height: 12),
                      FutureBuilder<List<dynamic>>(
                        future: _history,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(18),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          if (snapshot.hasError) {
                            final message = snapshot.error is ApiException
                                ? (snapshot.error as ApiException).message
                                : tkL10n(context).couldNotLoadScanHistory;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  message,
                                  style: tkText(
                                    context,
                                    size: 13,
                                    color: colors.bad,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () => setState(
                                    () => _history = ApiClient.instance
                                        .documentScans(),
                                  ),
                                  icon: const Icon(Icons.refresh),
                                  label: Text(
                                    tkL10n(context).retryLoadingScans,
                                  ),
                                ),
                              ],
                            );
                          }
                          final documents = snapshot.data ?? [];
                          if (documents.isEmpty) {
                            return Text(
                              tkL10n(context).completedScansEmpty,
                              style: tkText(
                                context,
                                size: 13,
                                color: colors.muted,
                              ),
                            );
                          }
                          return Column(
                            children: [
                              for (final raw in documents)
                                _historyItem(context, asMap(raw)),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _historyItem(BuildContext context, Map<String, dynamic> document) {
    final analysis = asMap(document['analysis']);
    final status = '${document['status'] ?? 'processing'}';
    final l10n = tkL10n(context);
    final tone = status == 'completed'
        ? 'good'
        : status == 'failed'
        ? 'bad'
        : 'warn';

    return ExpansionTile(
      backgroundColor: TkColors.of(context).surface,
      collapsedBackgroundColor: TkColors.of(context).surface,
      iconColor: TkColors.of(context).taskMeta,
      collapsedIconColor: TkColors.of(context).muted,
      textColor: TkColors.of(context).ink,
      collapsedTextColor: TkColors.of(context).ink,
      expansionAnimationStyle: motionController.enabled
          ? AnimationStyle.noAnimation
          : null,
      tilePadding: EdgeInsets.zero,
      title: Text(
        '${document['original_name'] ?? l10n.document}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tkText(context, size: 14, weight: 500),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: TkChip(
          label: switch (status) {
            'completed' => l10n.scanCompleted,
            'failed' => l10n.scanFailed,
            _ => l10n.scanProcessing,
          },
          tone: tone,
        ),
      ),
      children: [
        if (document['failure_message'] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${document['failure_message']}',
              style: tkText(context, size: 13, color: TkColors.of(context).bad),
            ),
          ),
        if (analysis.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: _analysisContent(context, analysis),
          ),
      ],
    );
  }

  Widget _analysisCard(
    BuildContext context,
    String title,
    Map<String, dynamic> analysis,
  ) {
    return TkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: tkText(context, size: 16, weight: 500)),
          const SizedBox(height: 12),
          _analysisContent(context, analysis),
        ],
      ),
    );
  }

  Widget _analysisContent(BuildContext context, Map<String, dynamic> analysis) {
    final l10n = tkL10n(context);
    final sections = <(String, String)>[
      ('summary', l10n.scanSummary),
      (
        analysis.containsKey('skillsDetected') ? 'skillsDetected' : 'skills',
        l10n.skillsFound,
      ),
      (
        analysis.containsKey('careerMatches') ? 'careerMatches' : 'job_roles',
        l10n.careerMatches,
      ),
      ('jobRecommendations', l10n.jobRecommendations),
      ('skillGaps', l10n.skillsToBuild),
      (
        analysis.containsKey('tesdaRecommendations')
            ? 'tesdaRecommendations'
            : 'tesda_training',
        l10n.tesdaTrainingConsider,
      ),
      ('learningRecommendations', l10n.learningRecommendations),
      (
        analysis.containsKey('nextActions') ? 'nextActions' : 'next_steps',
        l10n.nextSteps,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (analysis['keyFacts'] is List &&
            asList(analysis['keyFacts']).isNotEmpty) ...[
          Text(
            l10n.keyDetails,
            style: tkText(context, size: 13.5, weight: 500),
          ),
          const SizedBox(height: 4),
          for (final fact in asList(analysis['keyFacts']))
            if (fact is Map && fact['label'] != null && fact['value'] != null)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 2, bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${fact['label']}: ${fact['value']}',
                      style: tkText(context, size: 12.5),
                    ),
                    if (fact['evidence'] is String &&
                        (fact['evidence'] as String).trim().isNotEmpty)
                      Text(
                        '${l10n.documentEvidenceLabel}: ${fact['evidence']}',
                        style: tkText(
                          context,
                          size: 11.5,
                          color: TkColors.of(context).muted,
                        ),
                      ),
                  ],
                ),
              ),
        ],
        if (analysis['extractedFields'] is Map &&
            asMap(analysis['extractedFields']).values
                .any((value) => value != null && value != '')) ...[
          Text(
            l10n.readableDocumentDetails,
            style: tkText(context, size: 13.5, weight: 500),
          ),
          const SizedBox(height: 4),
          for (final entry in asMap(analysis['extractedFields']).entries)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
              child: Text(
                '${_fieldLabel(entry.key)}: ${entry.value == null
                    ? l10n.notReadableOrShown
                    : entry.value == true
                    ? 'Yes'
                    : entry.value == false
                    ? 'No'
                    : entry.value}',
                style: tkText(context, size: 12.5),
              ),
            ),
        ],
        for (final (key, label) in <(String, String)>[
          ('identityChecks', l10n.identityCrossCheck),
          ('requirementChecks', l10n.requirementCrossCheck),
        ])
          if (analysis[key] is List && asList(analysis[key]).isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 3),
              child: Text(
                label,
                style: tkText(context, size: 13.5, weight: 500),
              ),
            ),
            for (final check in asList(analysis[key]))
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
                child: Text(
                  _checkText(check),
                  style: tkText(
                    context,
                    size: 12.5,
                    color: TkColors.of(context).muted,
                  ),
                ),
              ),
          ],
        if (analysis['recommended_links'] is List &&
            asList(analysis['recommended_links']).isNotEmpty) ...[
          Text(
            l10n.openInTuklas,
            style: tkText(context, size: 13.5, weight: 500),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final item in asList(analysis['recommended_links']))
                if (item is Map &&
                    item['mobile_route'] is String &&
                    (item['mobile_route'] as String).startsWith('/') &&
                    !(item['mobile_route'] as String).startsWith('//'))
                  ActionChip(
                    avatar: const Icon(
                      Icons.open_in_new,
                      size: 15,
                      color: TkColors.violet,
                    ),
                    label: Text('${item['label'] ?? l10n.openPage}'),
                    onPressed: widget.onOpenLink == null
                        ? null
                        : () => widget.onOpenLink!(
                            item['mobile_route'] as String,
                          ),
                  ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        for (final (key, title) in sections) ...[
          if (analysis[key] != null && analysis[key] != '') ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 3),
              child: Text(
                title,
                style: tkText(context, size: 13.5, weight: 500),
              ),
            ),
            if (analysis[key] is List)
              for (final item in asList(analysis[key]))
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
                  child: _analysisItem(context, item),
                )
            else
              Text('${analysis[key]}', style: tkText(context, size: 13)),
          ],
        ],
      ],
    );
  }

  String _fieldLabel(String key) => switch (key) {
    'fullName' => tkL10n(context).name,
    'issuingOrganization' => tkL10n(context).issuingOrganization,
    'issueDate' => tkL10n(context).issueDate,
    'expiryDate' => tkL10n(context).expiryDate,
    'signaturePresent' => tkL10n(context).signatureVisible,
    'qualification' => tkL10n(context).qualification,
    _ => key,
  };

  String _checkText(dynamic check) {
    if (check is! Map) return '$check';
    final subject =
        check['field'] ?? check['requirement'] ?? tkL10n(context).checkLabel;
    final details = [
      check['status'],
      check['reason'],
      check['evidence'],
    ].where((value) => value != null && '$value'.trim().isNotEmpty).join(' · ');
    return '$subject: ${details.isEmpty ? tkL10n(context).noReadableComparison : details}';
  }

  String _analysisItemText(dynamic item) {
    if (item is! Map) return '$item';

    final title =
        item['title'] ?? item['name'] ?? tkL10n(context).recommendation;
    final reason = item['reason'];
    final description = item['description'];
    final source = item['source'] ?? item['site'];
    final details = <String>[
      if (tkSkillCoverageDetails(item).isNotEmpty) tkSkillCoverageDetails(item),
      if (reason != null && '$reason'.isNotEmpty) '$reason',
      if (description != null && '$description'.isNotEmpty) '$description',
      if (source != null && '$source'.isNotEmpty) '$source',
    ];

    return details.isEmpty ? '$title' : '$title — ${details.join(' · ')}';
  }

  Widget _analysisItem(BuildContext context, dynamic item) {
    final url = item is Map ? item['directUrl'] ?? item['url'] : null;
    final uri = url is String ? Uri.tryParse(url) : null;
    final resourceUri =
        uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? uri
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('• ${_analysisItemText(item)}', style: tkText(context, size: 13)),
        if (resourceUri != null)
          TextButton.icon(
            onPressed: () async {
              final opened = await launchUrl(
                resourceUri,
                mode: LaunchMode.externalApplication,
              );
              if (!opened && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tkL10n(context).couldNotOpenResource)),
                );
              }
            },
            icon: const Icon(Icons.open_in_new, size: 14),
            label: Text(tkL10n(context).openResource),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
            ),
          ),
      ],
    );
  }
}
