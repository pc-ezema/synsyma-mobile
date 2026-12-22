import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const _blue = Color(0xFF0057D9); // swap for AppColors.blueDark if you like

/// "Add photos" block for the Add Job form. Up to [max] photos, camera or gallery.
/// The parent owns the list: pass [photos] and update it in [onChanged].
class BookingPhotosField extends StatelessWidget {
  const BookingPhotosField({super.key, required this.photos, required this.onChanged, this.max = 6});

  final List<XFile> photos;
  final ValueChanged<List<XFile>> onChanged;
  final int max;

  Future<void> _add(BuildContext context) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(context, 'camera')),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(context, 'gallery')),
        ]),
      ),
    );
    if (source == null) return;

    final picker = ImagePicker();
    final room = max - photos.length;
    List<XFile> picked = [];
    try {
      if (source == 'camera') {
        final f = await picker.pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
        if (f != null) picked = [f];
      } else {
        // Smaller files upload faster and stay well under the 5 MB limit.
        picked = await picker.pickMultiImage(imageQuality: 80, maxWidth: 1600);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open photos. Check the app has permission.')));
      }
      return;
    }
    if (picked.isEmpty) return;

    final extra = picked.length > room;
    onChanged([...photos, ...picked.take(room)]);
    if (extra && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('You can add up to $max photos.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final full = photos.length >= max;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Add up to $max photos to show the contractor what needs doing.', style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)))),
        const SizedBox(width: 8),
        Text('${photos.length}/$max', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF6B7280))),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (var i = 0; i < photos.length; i++)
          _Thumb(
            key: ValueKey(photos[i].path),
            file: photos[i],
            onRemove: () => onChanged([...photos]..removeAt(i)),
          ),
        if (!full)
          InkWell(
            onTap: () => _add(context),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _blue.withOpacity(.5)),
                color: _blue.withOpacity(.05),
              ),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_a_photo_outlined, color: _blue, size: 22),
                SizedBox(height: 4),
                Text('Add', style: TextStyle(color: _blue, fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb({super.key, required this.file, required this.onRemove});
  final XFile file;
  final VoidCallback onRemove;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  late final Future<Uint8List> _bytes = widget.file.readAsBytes(); // read once, not on every rebuild

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FutureBuilder<Uint8List>(
              future: _bytes,
              builder: (_, s) => s.hasData
                  ? Image.memory(s.data!, fit: BoxFit.cover, cacheWidth: 300)
                  : Container(color: Colors.grey.shade200),
            ),
          ),
        ),
        Positioned(
          top: -6,
          right: -6,
          child: GestureDetector(
            onTap: widget.onRemove,
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ]),
    );
  }
}