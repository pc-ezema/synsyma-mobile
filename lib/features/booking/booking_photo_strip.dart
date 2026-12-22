import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Read-only row of the job photos on the booking detail screen. Tap one to view it full screen.
class BookingPhotoStrip extends StatelessWidget {
  const BookingPhotoStrip({super.key, required this.urls});
  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 84,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: urls.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _Viewer(urls: urls, start: i))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: urls[i],
                width: 84,
                height: 84,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: Colors.grey.shade200),
                errorWidget: (_, __, ___) => Container(color: Colors.grey.shade200, child: const Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Viewer extends StatelessWidget {
  const _Viewer({required this.urls, required this.start});
  final List<String> urls;
  final int start;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
      body: PageView.builder(
        controller: PageController(initialPage: start),
        itemCount: urls.length,
        itemBuilder: (_, i) => InteractiveViewer(
          child: Center(child: CachedNetworkImage(imageUrl: urls[i], fit: BoxFit.contain)),
        ),
      ),
    );
  }
}