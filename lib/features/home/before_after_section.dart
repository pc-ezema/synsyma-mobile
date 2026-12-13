import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import 'home_repository.dart';

/// One before/after pair, added by the admin.
class BeforeAfterItem {
  const BeforeAfterItem({required this.title, required this.beforeUrl, required this.afterUrl, this.serviceId});
  final String title;
  final String beforeUrl;
  final String afterUrl;
  final String? serviceId;

  factory BeforeAfterItem.fromJson(Map<String, dynamic> j) => BeforeAfterItem(
        title: j['title'] as String,
        beforeUrl: j['before_url'] as String,
        afterUrl: j['after_url'] as String,
        serviceId: j['service_id']?.toString(),
      );
}

final beforeAfterProvider = FutureProvider.autoDispose<List<BeforeAfterItem>>((ref) => ref.watch(homeRepositoryProvider).beforeAfter());

class BeforeAfterSection extends ConsumerWidget {
  const BeforeAfterSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(beforeAfterProvider).value ?? const <BeforeAfterItem>[];
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Before and after', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black)),
        const SizedBox(height: 10),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _Card(item: items[i]),
          ),
        ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.item});
  final BeforeAfterItem item;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 290,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: item.serviceId == null ? null : () => context.push('/service/${item.serviceId}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Row(children: [
                Expanded(child: _Photo(url: item.beforeUrl, label: 'Before')),
                const SizedBox(width: 2),
                Expanded(child: _Photo(url: item.afterUrl, label: 'After')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.navy)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.label});
  final String url;
  final String label;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover, // real photos should fill the box
          memCacheWidth: 450,
          placeholder: (_, __) => Container(color: const Color(0xFFE6F0FE)),
          errorWidget: (_, __, ___) => Container(color: const Color(0xFFE6F0FE), child: const Icon(Icons.image_not_supported_outlined, color: AppColors.blueDark)),
        ),
        Positioned(
          left: 8,
          bottom: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ),
      ]);
}