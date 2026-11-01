import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state_provider.dart';
import '../providers/change_filename_provider.dart';

class ChangeFilenameScreen extends StatefulWidget {
  const ChangeFilenameScreen({super.key});

  @override
  State<ChangeFilenameScreen> createState() => _ChangeFilenameScreenState();
}

class _ChangeFilenameScreenState extends State<ChangeFilenameScreen> {
  late final TextEditingController _templateController;

  @override
  void initState() {
    super.initState();
    _templateController = TextEditingController(
      text: context.read<ChangeFilenameProvider>().formatMask,
    );
  }

  @override
  void dispose() {
    _templateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragDone: (detail) {
        if (context.read<AppStateProvider>().currentIndex != 1) return;
        final files = detail.files.map((e) => File(e.path)).toList();
        context.read<ChangeFilenameProvider>().addFiles(files);
      },
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context),
            const SizedBox(height: 16),
            Expanded(child: _buildFileList(context)),
            const SizedBox(height: 16),
            _buildActionButtons(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final provider = context.watch<ChangeFilenameProvider>();

    // Keep text controller in sync if formatMask is changed externally
    if (_templateController.text != provider.formatMask) {
      _templateController.text = provider.formatMask;
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Change Filename', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Rename files based on creation, modified or EXIF Date Taken.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _templateController,
                    decoration: const InputDecoration(
                      labelText: 'Format Template',
                      hintText: 'e.g. IMG_<yyyyMMdd_HHmmss>_[nnnn]',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      context.read<ChangeFilenameProvider>().setFormatMask(val);
                      context.read<ChangeFilenameProvider>().previewNames();
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<DateSource>(
                    isExpanded: true,
                    value: provider.selectedSource,
                    decoration: const InputDecoration(
                      labelText: 'Date Source',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: DateSource.creation, child: Text('Creation Date')),
                      DropdownMenuItem(value: DateSource.modified, child: Text('Modified Date')),
                      DropdownMenuItem(value: DateSource.taken, child: Text('Date Taken (EXIF)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        context.read<ChangeFilenameProvider>().setDateSource(val);
                        context.read<ChangeFilenameProvider>().previewNames();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 16),
                FilledButton.icon(
                  onPressed: () async {
                    FilePickerResult? result = await FilePicker.platform.pickFiles(allowMultiple: true);
                    if (result != null) {
                      final files = result.paths.where((p) => p != null).map((p) => File(p!)).toList();
                      if (context.mounted) {
                        context.read<ChangeFilenameProvider>().addFiles(files);
                      }
                    }
                  },
                  icon: const Icon(Icons.folder_open),
                  label: const Text('Add Files'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Template quick presets & options
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Presets:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ActionChip(
                  label: const Text('IMG_<yyyyMMdd_HHmmss>_[nnnn]'),
                  onPressed: () {
                    context.read<ChangeFilenameProvider>().setFormatMask('IMG_<yyyyMMdd_HHmmss>_[nnnn]');
                    context.read<ChangeFilenameProvider>().previewNames();
                  },
                ),
                ActionChip(
                  label: const Text('<yyyy-MM-dd HH.mm.ss>'),
                  onPressed: () {
                    context.read<ChangeFilenameProvider>().setFormatMask('<yyyy-MM-dd HH.mm.ss>');
                    context.read<ChangeFilenameProvider>().previewNames();
                  },
                ),
                ActionChip(
                  label: const Text('<yyyyMMdd_HHmmss>'),
                  onPressed: () {
                    context.read<ChangeFilenameProvider>().setFormatMask('<yyyyMMdd_HHmmss>');
                    context.read<ChangeFilenameProvider>().previewNames();
                  },
                ),
                ActionChip(
                  label: const Text('Photo_[nnnn]_<yyyyMMdd>'),
                  onPressed: () {
                    context.read<ChangeFilenameProvider>().setFormatMask('Photo_[nnnn]_<yyyyMMdd>');
                    context.read<ChangeFilenameProvider>().previewNames();
                  },
                ),
              ],
            ),
            if (provider.selectedSource == DateSource.taken) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Checkbox(
                    value: provider.ignoreMissingDateTaken,
                    onChanged: (val) {
                      context.read<ChangeFilenameProvider>().toggleIgnoreMissingDateTaken(val ?? false);
                    },
                  ),
                  const Text('Ignore items that do not have EXIF Date Taken (skip rename)'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFileList(BuildContext context) {
    final provider = context.watch<ChangeFilenameProvider>();
    if (provider.items.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.upload_file, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('Drag and drop files here to rename', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      child: ListView.separated(
        itemCount: provider.items.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = provider.items[index];
          String title = item.originalName;
          String subtext = item.statusMessage ?? 'Error generating preview';
          Color subtextColor = Colors.red;

          if (!item.isError && item.previewName != null) {
            subtext = '-> ${item.previewName}';
            subtextColor = item.isSuccess ? Colors.green : Colors.blue;
          } else if (item.isError && item.previewName != null && provider.selectedSource == DateSource.taken) {
            subtext = '-> ${item.previewName} (${item.statusMessage})';
            subtextColor = Colors.orange;
          }

          return ListTile(
            leading: Icon(
              item.isSuccess
                  ? Icons.check_circle
                  : (item.isError && !(provider.selectedSource == DateSource.taken && !provider.ignoreMissingDateTaken)
                      ? Icons.error
                      : Icons.edit_document),
              color: item.isSuccess
                  ? Colors.green
                  : (item.isError
                      ? (item.hasDateTaken ? Colors.red : Colors.orange)
                      : Colors.blue),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: item.hasDateTaken ? FontWeight.bold : FontWeight.normal,
                      decoration: item.isSuccess ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (item.hasDateTaken)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.blue.withValues(alpha: 0.4)),
                    ),
                    child: const Text(
                      '(T)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue),
                    ),
                  ),
              ],
            ),
            subtitle: Text(subtext, style: TextStyle(color: subtextColor, fontWeight: FontWeight.bold)),
            trailing: IconButton(
              icon: const Icon(Icons.close, color: Colors.red),
              onPressed: () => context.read<ChangeFilenameProvider>().removeFile(item),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final provider = context.watch<ChangeFilenameProvider>();
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: provider.items.isEmpty || provider.isProcessing ? null : () => context.read<ChangeFilenameProvider>().clearFiles(),
          child: const Text('Clear List'),
        ),
        const SizedBox(width: 16),
        FilledButton.icon(
          onPressed: provider.items.isEmpty || provider.isProcessing ? null : () => context.read<ChangeFilenameProvider>().applyChanges(),
          icon: provider.isProcessing 
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) 
              : const Icon(Icons.save),
          label: Text(provider.isProcessing ? 'Processing... ' : 'Apply Names'),
        ),
      ],
    );
  }
}

