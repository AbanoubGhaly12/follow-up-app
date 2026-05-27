import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/utils/phone_validator.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../bloc/member_bloc.dart';
import '../../../../core/widgets/detail_view_sheet.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../templates/presentation/bloc/template_bloc.dart';
import '../../../templates/presentation/bloc/template_state.dart';
import '../../../templates/data/models/template_model.dart';
import '../../data/models/member_model.dart';
import '../../../zones/presentation/bloc/zone_bloc.dart';
import '../../../streets/presentation/bloc/street_bloc.dart';
import '../../../streets/presentation/bloc/street_event.dart';
import '../../../streets/presentation/bloc/street_state.dart';

class MembersListPage extends StatefulWidget {
  final String? familyId;
  final String? familyName;
  final bool isReadOnly;

  const MembersListPage({
    super.key,
    this.familyId,
    this.familyName,
    this.isReadOnly = false,
  });

  @override
  State<MembersListPage> createState() => _MembersListPageState();
}

class _MembersListPageState extends State<MembersListPage> {
  String _searchQuery = '';
  String? _selectedZoneId;
  String? _selectedStreetId;

  @override
  void initState() {
    super.initState();
    if (widget.familyId == null) {
      context.read<ZoneBloc>().add(LoadZones());
    }
    context.read<MemberBloc>().add(LoadMembers(familyId: widget.familyId));
  }

  Future<void> _callMember(String phone) async {
    final formatted = formatPhoneNumber(phone);
    if (!isValidPhoneNumber(formatted)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.invalidPhoneNumber),
          ),
        );
      }
      return;
    }
    final uri = Uri.parse('tel:$formatted');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _showTemplateSheet(BuildContext context, MemberModel member) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return BlocBuilder<TemplateBloc, TemplateState>(
          builder: (context, state) {
            if (state is TemplateLoaded) {
              final templates = state.templates;
              if (templates.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Center(
                    child: Text(
                      AppLocalizations.of(context)!.noTemplatesAvailable,
                    ),
                  ),
                );
              }
              return ListView.builder(
                shrinkWrap: true,
                itemCount: templates.length,
                itemBuilder: (ctx, index) {
                  final template = templates[index];
                  return ListTile(
                    leading: const Icon(Icons.textsms, color: Colors.blue),
                    title: Text(template.title),
                    subtitle: Text(
                      template.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showChannelPicker(context, member, template);
                    },
                  );
                },
              );
            }
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            );
          },
        );
      },
    );
  }

  void _showChannelPicker(
    BuildContext context,
    MemberModel member,
    TemplateModel template,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.sms, color: Colors.blue),
                title: const Text('SMS'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendMessage(member, template, 'sms');
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat, color: Colors.green),
                title: const Text('WhatsApp'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendMessage(member, template, 'whatsapp');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _sendMessage(
    MemberModel member,
    TemplateModel template,
    String method,
  ) async {
    final message = template.content.replaceAll('{MemberName}', member.name).replaceAll('{FirstName}', member.firstName);
    final encoded = Uri.encodeComponent(message);

    Uri? uri;
    if (method == 'sms') {
      uri = Uri.parse('sms:${member.mobileNumber.contains("+20") ? member.mobileNumber : "+20${member.mobileNumber}"}?body=$encoded');
    } else {
      final phone = (member.mobileNumber.contains("+20") ? member.mobileNumber : "+20${member.mobileNumber}").replaceAll(RegExp(r'[^0-9]'), '');
      uri = Uri.parse('https://wa.me/$phone?text=$encoded');
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(
          l10n.members,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: theme.appBarTheme.backgroundColor,
        actions: [
          BlocBuilder<AuthCubit, AuthState>(
            builder: (context, authState) {
              final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
              if (!isSuperAdmin || widget.isReadOnly) return const SizedBox();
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
                      context.read<MemberBloc>().add(const SyncOfflineMembers());
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Syncing offline members...'))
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
        child: BlocBuilder<MemberBloc, MemberState>(
          builder: (context, state) {
            if (state is MemberLoading) {
              return const Center(child: CircularProgressIndicator());
            } else if (state is MemberLoaded) {
              final filteredMembers = state.members.where((member) {
                final query = _searchQuery.toLowerCase();
                return member.name.toLowerCase().contains(query) ||
                    member.mobileNumber.toLowerCase().contains(query);
              }).toList();
  
              return Column(
                children: [
                  _buildSearchBar(l10n, theme),
                  if (widget.familyId == null) _buildFilters(l10n, theme),
                  Expanded(
                    child: filteredMembers.isEmpty
                        ? _buildEmptyState(l10n, theme)
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 600) {
                                return ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                                  itemCount: filteredMembers.length,
                                  itemBuilder: (context, index) {
                                    return _buildAnimatedCard(
                                      index,
                                      filteredMembers[index],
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
                                  itemCount: filteredMembers.length,
                                  itemBuilder: (context, index) {
                                    return _buildAnimatedCard(
                                      index,
                                      filteredMembers[index],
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
            } else if (state is MemberError) {
              return Center(child: Text(l10n.error(state.message)));
            }
            return Center(child: Text(l10n.initialState));
          },
        ),
      ),
      floatingActionButton: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) {
          final isSuperAdmin = (authState is AuthAuthenticated) && (authState.profile?.isSuperAdmin ?? false);
          if (!isSuperAdmin || widget.familyId == null || widget.isReadOnly) return const SizedBox();
          return FloatingActionButton.extended(
            onPressed: () => context.push('/families/${widget.familyId}/members/add'),
            label: Text(l10n.addMember),
            icon: const Icon(Icons.add),
            elevation: 4,
          );
        },
      ),
    );
  }

  Widget _buildAnimatedCard(int index, MemberModel member, AppLocalizations l10n, ThemeData theme) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 300 + (index * 50).clamp(0, 500)),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: _MemberCard(
              member: member,
              l10n: l10n,
              theme: theme,
              onTap: () => _showMemberDetails(member, l10n),
              onCall: () => _callMember(member.mobileNumber.contains("+20") ? member.mobileNumber : "+20${member.mobileNumber}"),
              onMessage: () => _showTemplateSheet(context, member),
              onFollowup: () {
                context.push(
                  '/families/${member.familyId}/followups/add?memberId=${member.id}&memberName=${Uri.encodeComponent(member.name)}&familyName=${Uri.encodeComponent(widget.familyName ?? '')}',
                );
              },
              onEdit: () {
                context.push(
                  '/families/${member.familyId}/members/edit',
                  extra: member,
                );
              },
              isReadOnly: widget.isReadOnly,
            ),
          ),
        );
      },
    );
  }

  void _showMemberDetails(MemberModel member, AppLocalizations l10n) {
    final df = DateFormat('dd MMM yyyy');
    DetailViewSheet.show(
      context,
      title: member.name,
      items: [
        DetailItem(l10n.memberTag, member.tag),
        DetailItem(l10n.name, member.name),
        DetailItem(l10n.isFamilyHead, member.isFamilyHead ? l10n.yes : l10n.no),
        DetailItem(l10n.mobileNumber, member.mobileNumber),
        DetailItem(l10n.email, member.email),
        if (member.birthdate != null)
          DetailItem(l10n.birthdate(df.format(member.birthdate!)), ''),
        DetailItem(l10n.nationalId, member.nationalId),
        DetailItem(l10n.profession, member.profession),
        DetailItem(l10n.maritalStatus, member.maritalStatus.name),
        DetailItem(l10n.familyRole, member.role.name),
        DetailItem(l10n.educationStage, member.collegeYear.name),
        DetailItem(l10n.confessionFather, member.confessionFather),
        DetailItem(l10n.confessionFatherChurch, member.confessionFatherChurchName),
        DetailItem(l10n.belongToChurch, member.belongToChurchName),
        DetailItem(l10n.weeklyOffDays, member.weeklyOffDays.join(', ')),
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
          final requiredHeaders = ['name', 'mobile_number', 'family_tag'];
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
              context.read<MemberBloc>().add(ImportMembersCsv(csvData));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Importing members...'))
              );
            }
          } else {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invalid CSV. Missing required columns (name, mobile_number, family_tag).'))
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
            Icons.people_outline_rounded,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.noMembersFound,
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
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

  Widget _buildFilters(AppLocalizations l10n, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _buildFilterDropdown(
              l10n.allZones,
              _selectedZoneId,
              context.watch<ZoneBloc>().state,
              (val) {
                setState(() {
                  _selectedZoneId = val;
                  _selectedStreetId = null;
                });
                if (val != null) context.read<StreetBloc>().add(LoadStreets(zoneId: val));
                _reloadMembers();
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildFilterDropdown(
              l10n.allStreets,
              _selectedStreetId,
              context.watch<StreetBloc>().state,
              (val) {
                setState(() => _selectedStreetId = val);
                _reloadMembers();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown(
    String label,
    String? value,
    dynamic state,
    void Function(String?) onChanged,
  ) {
    List<DropdownMenuItem<String?>> items = [
      DropdownMenuItem(value: null, child: Text(label)),
    ];
    
    if (state is ZoneLoaded) {
      items.addAll(state.zones.map((z) => DropdownMenuItem(value: z.id, child: Text(z.name))));
    } else if (state is StreetLoaded && _selectedZoneId != null) {
      items.addAll(state.streets.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))));
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  void _reloadMembers() {
    context.read<MemberBloc>().add(
      LoadMembers(
        familyId: widget.familyId,
        zoneId: _selectedZoneId,
        streetId: _selectedStreetId,
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final MemberModel member;
  final AppLocalizations l10n;
  final ThemeData theme;
  final VoidCallback onTap;
  final VoidCallback onCall;
  final VoidCallback onMessage;
  final VoidCallback onFollowup;
  final VoidCallback onEdit;
  final bool isReadOnly;

  const _MemberCard({
    required this.member,
    required this.l10n,
    required this.theme,
    required this.onTap,
    required this.onCall,
    required this.onMessage,
    required this.onFollowup,
    required this.onEdit,
    required this.isReadOnly,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = member.isDead ? Colors.blueGrey.shade700 : Colors.indigo.shade600;
    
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
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Container(
                    width: 6,
                    color: statusColor,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  member.name,
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: member.isDead ? Colors.grey.shade600 : Colors.black87,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _buildRoleBadge(),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (member.isFollowedUpThisMonth && member.lastFollowupDate != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded, color: Colors.green, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.followedUpOn(DateFormat('dd/MM/yyyy').format(member.lastFollowupDate!)),
                                    style: const TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              Icon(Icons.phone_rounded, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 6),
                              Text(
                                member.mobileNumber,
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                              ),
                            ],
                          ),
                          const Spacer(),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (!member.isDead) ...[
                                _ActionButton(
                                  icon: Icons.phone_forwarded_rounded,
                                  color: Colors.green,
                                  onPressed: onCall,
                                ),
                                const SizedBox(width: 8),
                                _ActionButton(
                                  icon: Icons.textsms_rounded,
                                  color: Colors.orange,
                                  onPressed: onMessage,
                                ),
                                const SizedBox(width: 8),
                                _ActionButton(
                                  icon: Icons.assignment_turned_in_rounded,
                                  color: Colors.indigo,
                                  onPressed: onFollowup,
                                ),
                              ],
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
      ),
    );
  }

  Widget _buildRoleBadge() {
    String roleName = '';
    switch (member.role) {
      case MemberRole.father: roleName = l10n.husband; break;
      case MemberRole.mother: roleName = l10n.wife; break;
      case MemberRole.child: roleName = l10n.son; break;
      case MemberRole.member: roleName = l10n.member; break;
      case MemberRole.unSpecified: roleName = l10n.unSpecified; break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.primaryColor.withAlpha(20),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        roleName,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: theme.primaryColor,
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

