import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import '../bloc/street_bloc.dart';
import '../bloc/street_event.dart';
import '../bloc/street_state.dart';
import '../../../../core/widgets/detail_view_sheet.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';

class StreetsListPage extends StatefulWidget {
  final String? zoneId;
  final bool isReadOnly;

  const StreetsListPage({super.key, this.zoneId, this.isReadOnly = false});

  @override
  State<StreetsListPage> createState() => _StreetsListPageState();
}

class _StreetsListPageState extends State<StreetsListPage> {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    context.read<StreetBloc>().add(LoadStreets(zoneId: widget.zoneId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.streets), // We will add to l10n
        actions: [
          BlocBuilder<AuthCubit, AuthState>(
            builder: (context, authState) {
              final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
              if (!isSuperAdmin || widget.isReadOnly || widget.zoneId == null) return const SizedBox();
              return Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.upload_file),
                    tooltip: 'Import CSV',
                    onPressed: () async {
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
                          
                          if (fields.length > 1) { // headers + at least 1 row
                            final headers = fields.first.map((e) => e.toString().toLowerCase().trim()).toList();
                            final nameIndex = headers.indexOf('name');
                            final tagIndex = headers.indexOf('tag');
                            
                            if (nameIndex != -1 && tagIndex != -1) {
                              final List<Map<String, dynamic>> csvData = [];
                              for (var i = 1; i < fields.length; i++) {
                                final row = fields[i];
                                csvData.add({
                                  'name': nameIndex < row.length ? row[nameIndex] : '',
                                  'tag': tagIndex < row.length ? row[tagIndex] : '',
                                });
                              }
                              if (context.mounted) {
                                context.read<StreetBloc>().add(ImportStreetsCsv(csvData, widget.zoneId!));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Importing streets...'))
                                );
                              }
                            } else {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Invalid CSV. Missing "name" or "tag" column.'))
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
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.cloud_upload),
                    tooltip: 'Upload offline to Cloud',
                    onPressed: () {
                      context.read<StreetBloc>().add(const SyncOfflineStreets());
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Syncing offline streets...'))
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
        child: BlocBuilder<StreetBloc, StreetState>(
          builder: (context, state) {
            if (state is StreetLoading) {
              return const Center(child: CircularProgressIndicator());
            } else if (state is StreetLoaded) {
              final filteredStreets =
                  state.streets.where((street) {
                    return street.name.toLowerCase().contains(
                      _searchQuery.toLowerCase(),
                    );
                  }).toList();
  
              if (filteredStreets.isEmpty) {
                return Column(
                  children: [
                    _buildSearchBar(l10n),
                    Expanded(child: Center(child: Text(l10n.noStreetsFound))),
                  ],
                );
              }
              return Column(
                children: [
                  _buildSearchBar(l10n),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filteredStreets.length,
                      itemBuilder: (context, index) {
                        final street = filteredStreets[index];
  
                        return Card(
                          elevation: 4,
                          margin: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                left: BorderSide(
                                  color: Colors.orange.shade700,
                                  width: 6,
                                ),
                              ),
                            ),
                            child: ListTile(
                              title: Text(street.name),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.visibility,
                                      color: Colors.teal,
                                    ),
                                    onPressed: () {
                                      DetailViewSheet.show(
                                        context,
                                        title: street.name,
                                        items: [
                                          DetailItem(l10n.name, street.name),
                                          DetailItem(l10n.streetTag, street.tag),
                                          DetailItem(l10n.zoneId, street.zoneId),
                                        ],
                                      );
                                    },
                                  ),
                                  BlocBuilder<AuthCubit, AuthState>(
                                    builder: (context, authState) {
                                      final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
                                      if (!isSuperAdmin || widget.isReadOnly) return const SizedBox();
                                      return IconButton(
                                        icon: const Icon(
                                          Icons.edit,
                                          color: Colors.blue,
                                        ),
                                        onPressed: () {
                                          context.push(
                                            '/zones/${street.zoneId}/streets/edit',
                                            extra: street,
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                              onTap: () {
                                String path = '/streets/${street.id}';
                                if (widget.isReadOnly) {
                                  path += '?other=true';
                                }
                                context.push(path);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            } else if (state is StreetError) {
              return Center(child: Text(l10n.error(state.message)));
            }
            return Container();
          },
        ),
      ),
      floatingActionButton: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) {
          final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
          if (!isSuperAdmin || widget.zoneId == null || widget.isReadOnly) return const SizedBox();
          return FloatingActionButton(
            child: const Icon(Icons.add),
            onPressed: () {
              context.push('/zones/${widget.zoneId}/streets/add');
            },
          );
        },
      ),
    );
  }

  Widget _buildSearchBar(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: TextField(
        decoration: InputDecoration(
          labelText: l10n.search,
          prefixIcon: const Icon(Icons.search),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 16,
          ),
        ),
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
      ),
    );
  }
}
