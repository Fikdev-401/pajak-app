import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/petua_model.dart';
import '../../../data/repositories/operasional_repository.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'petua_form_page.dart';
import 'widgets.dart';

class PetuaListPage extends StatefulWidget {
  const PetuaListPage({super.key});

  @override
  State<PetuaListPage> createState() => _PetuaListPageState();
}

class _PetuaListPageState extends State<PetuaListPage> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  List<PetuaModel> _items = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await context.read<OperasionalRepository>().getPetua();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            error is ApiException ? error.message : 'Gagal memuat petua.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = context.select<AuthBloc, bool>(
      (bloc) => !(bloc.state.user?.isReadOnlyRole ?? false),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const PetuaFormPage()),
                );
                if (created == true && mounted) _load();
              },
              icon: const Icon(Icons.add),
              label: const Text('Petua\''),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? EmptyState(
                      icon: Icons.favorite_border,
                      message: canCreate
                          ? 'Belum ada catatan petua\'.'
                          : 'Belum ada petua\' yang dapat Anda lihat.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final petua = _items[index];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          petua.namaPesta,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                      Chip(
                                        label: Text(petua.jenis),
                                        visualDensity:
                                            VisualDensity.compact,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${petua.namaPemberi} → '
                                    '${petua.ditujukanKepada}',
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    petua.isUang
                                        ? formatRupiah(petua.nominal ?? 0)
                                        : petua.ringkasan,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatTanggal(petua.tanggalAcara),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                  if ((petua.catatan ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      petua.catatan!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
