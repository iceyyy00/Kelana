import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../models/place.dart';
import '../../providers/saved_itineraries_provider.dart';
import '../../providers/trip_creation_provider.dart';
import '../../widgets/kelana_navigation.dart';

class SavedItinerariesScreen extends ConsumerStatefulWidget {
  const SavedItinerariesScreen({super.key});

  @override
  ConsumerState<SavedItinerariesScreen> createState() =>
      _SavedItinerariesScreenState();
}

class _SavedItinerariesScreenState
    extends ConsumerState<SavedItinerariesScreen> {
  final _shareCodeInputController = TextEditingController();
  int _selectedTab = 0;

  @override
  void dispose() {
    _shareCodeInputController.dispose();
    super.dispose();
  }

  void _showEnterCodeDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Buka Itinerary Teman'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Masukkan Kode Share (contoh: KLN-AB12CD):',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _shareCodeInputController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  hintText: 'KLN-XXXXXX',
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final code = _shareCodeInputController.text.trim();
                if (code.isNotEmpty) {
                  Navigator.pop(context);
                  final client = ref.read(apiClientProvider);
                  final messenger = ScaffoldMessenger.of(this.context);
                  final found = await client.getSharedItinerary(code);
                  if (found != null && mounted) {
                    ref
                        .read(savedItinerariesProvider.notifier)
                        .saveItinerary(found);
                    messenger.showSnackBar(
                      const SnackBar(
                          content: Text('Itinerary berhasil dimuat!')),
                    );
                  } else if (mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Kode tidak ditemukan atau server offline.')),
                    );
                  }
                }
              },
              child: const Text('Buka'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final savedPlaces = ref.watch(savedPlacesProvider);

    return Scaffold(
      backgroundColor: AppColors.bgSand,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                          child: Text('Tersimpan',
                              style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark))),
                      Text('${savedPlaces.length} item',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                      IconButton(
                        onPressed: _showEnterCodeDialog,
                        tooltip: 'Masukkan kode share',
                        icon: const Icon(Icons.add_link_rounded),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const Text(
                    'Tempat dan ide yang ingin Anda kunjungi.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        color: AppColors.surfaceVariantHigh,
                        borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        _savedTab('Tempat', Icons.place_outlined, 0),
                        _savedTab('Ide', Icons.lightbulb_outline_rounded, 1),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _selectedTab == 0
                  ? _buildSavedPlaces(savedPlaces)
                  : _buildIdeasTab(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const KelanaBottomNavigation(currentPath: '/saved'),
    );
  }

  Widget _savedTab(String label, IconData icon, int index) {
    final selected = _selectedTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedTab = index),
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
              color: selected ? AppColors.cardSurface : Colors.transparent,
              borderRadius: BorderRadius.circular(11)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 17,
                  color:
                      selected ? AppColors.primary : AppColors.textSecondary),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSavedPlaces(List<Place> places) {
    if (places.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded,
                  size: 44, color: AppColors.textSecondary),
              SizedBox(height: 12),
              Text(
                'Belum ada tempat tersimpan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Simpan destinasi dari detail itinerary untuk menemukannya di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final currency =
        NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        kelanaFloatingNavBarClearance(context),
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
              color: AppColors.surfaceVariantLow,
              borderRadius: BorderRadius.circular(14)),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.route_outlined, color: AppColors.primary),
              SizedBox(width: 10),
              Expanded(
                  child: Text(
                      'Rekomendasi Berdasarkan Preferensi Anda\nTempat dari perjalanan tersimpan dikumpulkan di sini.',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: AppColors.textSecondary))),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Tempat Tersimpan  ·  ${places.length}',
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark)),
        const SizedBox(height: 10),
        ...places.map((place) => Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (place.photoUrl.isNotEmpty)
                    Image.network(place.photoUrl,
                        height: 150,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _placeImagePlaceholder())
                  else
                    _placeImagePlaceholder(),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                                child: Text(place.name,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDark))),
                            Text('★ ${place.rating}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.warning,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(place.category,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.accent)),
                        const SizedBox(height: 5),
                        Text(place.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  ref
                                      .read(tripCreationProvider.notifier)
                                      .togglePlaceSelection(place);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              '${place.name} ditambahkan ke rencana')));
                                  context.go('/chat');
                                },
                                icon: const Icon(Icons.add_circle_outline,
                                    size: 18),
                                label: const Text('Tambah ke rencana'),
                                style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton(
                              tooltip: 'Hapus dari tempat tersimpan',
                              onPressed: () => ref
                                  .read(savedPlacesProvider.notifier)
                                  .togglePlace(place),
                              icon: const Icon(
                                Icons.bookmark_remove_rounded,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                                place.estimatedPrice == 0
                                    ? 'Gratis'
                                    : currency.format(place.estimatedPrice),
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  Widget _buildIdeasTab() => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lightbulb_outline_rounded,
                  size: 44, color: AppColors.textSecondary),
              SizedBox(height: 12),
              Text('Ide perjalanan akan muncul di sini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ),
      );

  Widget _placeImagePlaceholder() => Container(
        height: 150,
        color: AppColors.surfaceVariantHigh,
        child: const Center(
            child: Icon(Icons.landscape_outlined,
                size: 38, color: AppColors.textSecondary)),
      );
}
