import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GerenciarHorarios extends StatefulWidget {
  const GerenciarHorarios({super.key});

  @override
  State<GerenciarHorarios> createState() => _GerenciarHorariosState();
}

class _GerenciarHorariosState extends State<GerenciarHorarios> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  final List<String> dias = [
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
    'Sábado',
    'Domingo',
  ];

  final Map<String, bool> diasAtivos = {
    'Segunda-feira': true,
    'Terça-feira': true,
    'Quarta-feira': true,
    'Quinta-feira': true,
    'Sexta-feira': true,
    'Sábado': true,
    'Domingo': false,
  };

  TimeOfDay abertura = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay fechamento = const TimeOfDay(hour: 22, minute: 0);

  bool carregando = true;
  bool salvando = false;

  @override
  void initState() {
    super.initState();
    carregarConfiguracoes();
  }

  String formatarHora(TimeOfDay hora) {
    return '${hora.hour.toString().padLeft(2, '0')}:'
        '${hora.minute.toString().padLeft(2, '0')}';
  }

  TimeOfDay converterHora(String valor) {
    final partes = valor.split(':');

    return TimeOfDay(hour: int.parse(partes[0]), minute: int.parse(partes[1]));
  }

  Future<void> carregarConfiguracoes() async {
    try {
      final documento = await firestore
          .collection('configuracoes')
          .doc('horarios')
          .get();

      if (documento.exists) {
        final dados = documento.data()!;

        final diasSalvos = dados['diasAtivos'];

        if (diasSalvos is Map) {
          for (final dia in dias) {
            if (diasSalvos[dia] is bool) {
              diasAtivos[dia] = diasSalvos[dia] as bool;
            }
          }
        }

        if (dados['abertura'] is String) {
          abertura = converterHora(dados['abertura']);
        }

        if (dados['fechamento'] is String) {
          fechamento = converterHora(dados['fechamento']);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar configurações: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          carregando = false;
        });
      }
    }
  }

  Future<void> salvarConfiguracoes() async {
    final minutosAbertura = abertura.hour * 60 + abertura.minute;
    final minutosFechamento = fechamento.hour * 60 + fechamento.minute;

    if (minutosFechamento <= minutosAbertura) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O fechamento deve ser depois da abertura.'),
        ),
      );
      return;
    }

    if (!diasAtivos.values.any((ativo) => ativo)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ative pelo menos um dia de funcionamento.'),
        ),
      );
      return;
    }

    setState(() {
      salvando = true;
    });

    try {
      await firestore.collection('configuracoes').doc('horarios').set({
        'diasAtivos': diasAtivos,
        'abertura': formatarHora(abertura),
        'fechamento': formatarHora(fechamento),
        'atualizadoEm': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Horários salvos com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          salvando = false;
        });
      }
    }
  }

  Future<void> selecionarHorario(bool isAbertura) async {
    final escolhido = await showTimePicker(
      context: context,
      initialTime: isAbertura ? abertura : fechamento,
    );

    if (escolhido != null && mounted) {
      setState(() {
        if (isAbertura) {
          abertura = escolhido;
        } else {
          fechamento = escolhido;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      appBar: AppBar(
        title: const Text(
          'Gerenciar horários',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),

      body: carregando
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Dias de funcionamento',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      ...dias.map((dia) {
                        return Card(
                          child: SwitchListTile(
                            title: Text(dia),
                            value: diasAtivos[dia]!,
                            activeThumbColor: Colors.green,
                            onChanged: (valor) {
                              setState(() {
                                diasAtivos[dia] = valor;
                              });
                            },
                          ),
                        );
                      }),

                      const SizedBox(height: 20),

                      const Text(
                        'Horário de funcionamento',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Card(
                        child: ListTile(
                          title: const Text('Abertura'),
                          subtitle: Text(formatarHora(abertura)),
                          trailing: const Icon(Icons.access_time),
                          onTap: () => selecionarHorario(true),
                        ),
                      ),

                      Card(
                        child: ListTile(
                          title: const Text('Fechamento'),
                          subtitle: Text(formatarHora(fechamento)),
                          trailing: const Icon(Icons.access_time),
                          onTap: () => selecionarHorario(false),
                        ),
                      ),
                    ],
                  ),
                ),

                SafeArea(
                  top: false,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    color: Colors.white,
                    child: ElevatedButton.icon(
                      onPressed: salvando ? null : salvarConfiguracoes,
                      icon: salvando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save),
                      label: Text(
                        salvando ? 'Salvando...' : 'Salvar configurações',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
