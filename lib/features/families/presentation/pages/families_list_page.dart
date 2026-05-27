import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../bloc/family_bloc.dart';
import '../../../../core/widgets/detail_view_sheet.dart';
import 'package:intl/intl.dart';

import 'package:google_fonts/google_fonts.dart';

class FamiliesListPage extends StatefulWidget {
  final String? streetId;
  final bool isReadOnly;

  const FamiliesListPage({super.key, this.streetId, this.isReadOnly = false});

  @override
  State<FamiliesListPage> createState() => _FamiliesListPageState();
}

class _FamiliesListPageState extends State<FamiliesListPage> {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    context.read<FamilyBloc>().add(LoadFamilies(streetId: widget.streetId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(
          l10n.families,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: theme.appBarTheme.backgroundColor,
        actions: [
          BlocBuilder<AuthCubit, AuthState>(
            builder: (context, authState) {
              final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
              if (!isSuperAdmin || widget.isReadOnly || widget.streetId == null) return const SizedBox();
              return Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.upload_file_rounded),
                    tooltip: 'Import CSV',
                    onPressed: () => _handleCsvImport(context),
                  ),
                  IconButton(
                    icon: const Icon(Icons.cloud_upload_rounded),
                    tooltip: 'Upload offline to Cloud',
                    onPressed: () {
                      context.read<FamilyBloc>().add(const SyncOfflineFamilies());
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Syncing offline families...'))
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<FamilyBloc, FamilyState>(
          builder: (context, state) {
            if (state is FamilyLoading) {
              return const Center(child: CircularProgressIndicator());
            } else if (state is FamilyLoaded) {
              final filteredFamilies = state.families.where((family) {
                final query = _searchQuery.toLowerCase();
                return family.familyHead.toLowerCase().contains(query) ||
                    family.landline.toLowerCase().contains(query);
              }).toList();
  
              return Column(
                children: [
                  _buildSearchBar(l10n, theme),
                  Expanded(
                    child: filteredFamilies.isEmpty
                        ? _buildEmptyState(l10n, theme)
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 600) {
                                return ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                                  itemCount: filteredFamilies.length,
                                  itemBuilder: (context, index) {
                                    return _buildAnimatedCard(
                                      index,
                                      filteredFamilies[index],
                                      l10n,
                                      theme,
                                    );
                                  },
                                );
                              } else {
                                final crossAxisCount = constraints.maxWidth < 900 ? 2 : 3;
                                return GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    childAspectRatio: 1.4,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                  ),
                                  itemCount: filteredFamilies.length,
                                  itemBuilder: (context, index) {
                                    return _buildAnimatedCard(
                                      index,
                                      filteredFamilies[index],
                                      l10n,
                                      theme,
                                    );
                                  },
                                );
                              }
                            },
                          ),
                  ),
                ],
              );
            } else if (state is FamilyError) {
              return Center(child: Text(l10n.error(state.message)));
            }
            return Center(child: Text(l10n.initialState));
          },
        ),
      ),
      floatingActionButton: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) {
          final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
          if (!isSuperAdmin || widget.streetId == null || widget.isReadOnly) return const SizedBox();
          return FloatingActionButton.extended(
            onPressed: () => context.push('/streets/${widget.streetId}/families/add'),
            label: Text(l10n.addFamily),
            icon: const Icon(Icons.add),
            elevation: 4,
          );
        },
      ),
    );
  }

  Widget _buildAnimatedCard(int index, dynamic family, AppLocalizations l10n, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 300 + (index * 50).clamp(0, 500)),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: _FamilyCard(
              family: family,
              l10n: l10n,
              theme: theme,
              onTap: () {
                String path = '/families/${family.id}?familyName=${Uri.encodeComponent(family.familyHead)}';
                if (widget.isReadOnly) path += '&other=true';
                context.push(path);
              },
              onFollowups: () {
                String path = '/families/${family.id}/followups?familyName=${Uri.encodeComponent(family.familyHead)}';
                if (widget.isReadOnly) path += '&other=true';
                context.push(path);
              },
              onDetails: () => _showFamilyDetails(family, l10n),
              onEdit: () {
                context.push(
                  '/streets/${family.streetId}/families/edit',
                  extra: family,
                );
              },
              isReadOnly: widget.isReadOnly,
            ),
          ),
        );
      },
    );
  }

  void _showFamilyDetails(dynamic family, AppLocalizations l10n) {
    final addr = family.addressInfo;
    DetailViewSheet.show(
      context,
      title: family.familyHead.isNotEmpty ? family.familyHead : l10n.families,
      items: [
        DetailItem(l10n.familyHead, family.familyHead),
        DetailItem(l10n.familyTag, family.tag),
        DetailItem(l10n.mobileNumber, family.mobileNumber),
        DetailItem(l10n.landline, family.landline),
        DetailItem(l10n.streetName, addr.street),
        DetailItem(l10n.buildingNumber, addr.buildingNumber),
        DetailItem(l10n.floorNumber, addr.floorNumber),
        DetailItem(l10n.flatNumber, addr.flatNumber),
        DetailItem(l10n.streetFrom, addr.streetFrom),
        if (family.marriageDate != null)
          DetailItem(l10n.marriageDate(DateFormat('dd MMM yyyy').format(family.marriageDate!)), ''),
      ],
    );
  }

  Future<void> _handleCsvImport(BuildContext context) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    if (result != null) {
      try {
        String csvString;
        if (result.files.single.bytes != null) {
          csvString = utf8.decode(result.files.single.bytes!);
        } else {
          final file = File(result.files.single.path!);
          csvString = await file.readAsString();
        }
        final eol = csvString.contains('\r\n') ? '\r\n' : '\n';
        final fields = CsvToListConverter(eol: eol).convert(csvString);
        
        if (fields.length > 1) {
          final headers = fields.first.map((e) => e.toString().toLowerCase().trim()).toList();
          final requiredHeaders = ['family_head'];
          final hasAll = requiredHeaders.every((h) => headers.contains(h));
          
          if (hasAll) {
            final List<Map<String, dynamic>> csvData = [];
            for (var i = 1; i < fields.length; i++) {
              final row = fields[i];
              Map<String, dynamic> rowData = {};
              for (String h in headers) {
                final index = headers.indexOf(h);
                rowData[h] = index < row.length ? row[index] : '';
              }
              csvData.add(rowData);
            }
            if (context.mounted) {
              context.read<FamilyBloc>().add(ImportFamiliesCsv(csvData, widget.streetId!));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Importing families...'))
              );
            }
          } else {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invalid CSV. Missing "family_head" column.'))
              );
            }
          }
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error parsing CSV: $e'))
          );
        }
      }
    }
  }

  Widget _buildEmptyState(AppLocalizations l10n, ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.home_work_outlined,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.noFamiliesFound,
            style: GoogleFonts.outfit(
              fontSize: 18,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(AppLocalizations l10n, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(13),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          decoration: InputDecoration(
            hintText: l10n.search,
            prefixIcon: Icon(Icons.search_rounded, color: theme.primaryColor),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          ),
          onChanged: (value) => setState(() => _searchQuery = value),
        ),
      ),
    );
  }
}

class _FamilyCard extends StatelessWidget {
  final dynamic family;
  final AppLocalizations l10n;
  final ThemeData theme;
  final VoidCallback onTap;
  final VoidCallback onFollowups;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final bool isReadOnly;

  const _FamilyCard({
    required this.family,
    required this.l10n,
    required this.theme,
    required this.onTap,
    required this.onFollowups,
    required this.onDetails,
    required this.onEdit,
    required this.isReadOnly,
  });

  @override
  Widget build(BuildContext context) {
    final address = family.addressInfo;
    final subtitle = '${address.buildingNumber}, ${address.street}';
    final headText = family.familyHead.isNotEmpty ? family.familyHead : l10n.families;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
          child: Row(
            children: [
              Container(
                width: 6,
                color: Colors.green.shade600,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              headText,
                              style: GoogleFonts.outfit(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (family.isFollowedUpThisMonth && family.lastFollowupDate != null)
                            Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, color: Colors.green, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.followedUpOn(DateFormat('dd/MM/yyyy').format(family.lastFollowupDate!)),
                                  style: const TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.location_on_rounded, size: 14, color: Colors.grey.shade500),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              subtitle,
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.phone_rounded, size: 14, color: Colors.grey.shade500),
                          const SizedBox(width: 6),
                          Text(
                            family.landline,
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Divider(height: 16),
                      Row(
                        children: [
                          _ActionChip(
                            label: l10n.followups,
                            icon: Icons.history_rounded,
                            color: Colors.orange.shade800,
                            onPressed: onFollowups,
                          ),
                          const Spacer(),
                          _ActionButton(
                            icon: Icons.visibility_rounded,
                            color: Colors.teal,
                            onPressed: onDetails,
                          ),
                          if (!isReadOnly) ...[
                            const SizedBox(width: 8),
                            _ActionButton(
                              icon: Icons.edit_note_rounded,
                              color: Colors.blue,
                              onPressed: onEdit,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const _ActionChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }
}
