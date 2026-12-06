import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class Agendamentos extends StatelessWidget {
  const Agendamentos({super.key});

  String formatarData(dynamic valor) {
    if (valor == null) return 'Data não informada';

    DateTime data;

    if (valor is Timestamp) {
      data = valor.toDate();
    } else if (valor is DateTime) {
      data = valor;
    } else {
      return 'Data inválida';
    }

    return '${data.day.toString().padLeft(2, '0')}/'
        '${data.month.toString().padLeft(2, '0')}/'
        '${data.year}';
  }

  String formatarHora(dynamic valor) {
    if (valor == null) return '--:--';

    DateTime data;

    if (valor is Timestamp) {
      data = valor.toDate();
    } else if (valor is DateTime) {
      data = valor;
    } else {
      return '--:--';
    }

    return '${data.hour.toString().padLeft(2, '0')}:'
        '${data.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      appBar: AppBar(
        title: const Text(
          'Agendamentos',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('agendamentos')
            .orderBy('inicio')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Erro ao carregar os agendamentos.'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.calendar_month, size: 70, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'Nenhum agendamento encontrado.',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            );
          }

          final agendamentos = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: agendamentos.length,
            itemBuilder: (context, index) {
              final dados = agendamentos[index].data() as Map<String, dynamic>;

              final cliente = dados['cliente'] ?? 'Cliente';
              final telefone = dados['telefone'] ?? 'Não informado';
              final inicio = dados['inicio'];
              final fim = dados['fim'];
              final duracao = dados['duracao'] ?? 'Não informada';
              final status = dados['status'] ?? 'Sem status';

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.person,
                            color: Colors.green,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              cliente.toString(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const Divider(height: 24),

                      Text('Telefone: $telefone'),
                      const SizedBox(height: 8),

                      Text('Data: ${formatarData(inicio)}'),
                      const SizedBox(height: 8),

                      Text(
                        'Horário: ${formatarHora(inicio)} '
                        'às ${formatarHora(fim)}',
                      ),
                      const SizedBox(height: 8),

                      Text('Duração: $duracao'),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          const Text(
                            'Status: ',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Chip(
                            label: Text(status.toString()),
                            backgroundColor: Colors.green.shade100,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
