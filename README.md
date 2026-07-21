# Hermes Mobile 🧠📱

**Seu Agente Pessoal de IA — direto no seu iPhone.**

Hermes Mobile é a versão para iOS do [Hermes Agent](https://hermes-agent.nousresearch.com/), um assistente pessoal de IA com **LLM local**, **memória persistente de longo prazo**, **planejador inteligente**, **voz**, **visão** e **dezenas de ferramentas integradas** — tudo rodando no seu dispositivo com privacidade total.

> *"O Hermes não é apenas um aplicativo. É um sistema operacional cognitivo pessoal."*

---

## ✨ Funcionalidades

| Categoria | Funcionalidade | Status |
|-----------|---------------|--------|
| 💬 **Chat** | Interface de conversa completa com histórico | ✅ |
| 🎤 **Voz** | Reconhecimento de fala e síntese de voz (pt-BR) | ✅ |
| 🧠 **LLM Local** | Suporte a Qwen, Gemma, Phi via MLX/CoreML | ✅ |
| 🗃️ **Memória** | Cognitive Memory System com 4 camadas | ✅ |
| 📅 **Planejador** | Decomposição de intenções em tarefas executáveis | ✅ |
| 📷 **Visão** | OCR, detecção de objetos, análise de imagens | ✅ |
| 🔧 **Ferramentas** | 15+ ferramentas: busca, calendário, email, etc. | ✅ |
| 🔒 **Privacidade** | Offline-first, permissões granulares por ferramenta | ✅ |
| 🌙 **Consolidação** | Rotina noturna de organização da memória | ✅ |
| 🧩 **Skills** | Sistema extensível de habilidades | 🚧 |

---

## 🏗️ Arquitetura

```
                    Hermes Mobile
                        |
                    SwiftUI
                        |
               Hermes Runtime
                        |
             Compatibility Layer
                        |
            Hermes Agent Core (adaptado)
                        |
       Planner / Memory / Tool Manager
                        |
          Local LLM Runtime (MLX/CoreML)
                        |
      iOS Native Frameworks (Camera, Photos...)
```

### Módulos Principais

```
HermesCore/
├── Runtime/         → Ciclo de vida, estados, tasks
├── Agent/           → HermesAgent unificado
├── Planner/         → Decomposição e execução de planos
├── Memory/          → CMS — Episódica, Semântica, Procedural
├── LLM/             → MLX inference engine
├── Voice/           → STT + TTS (AVFoundation/Speech)
├── Vision/          → Camera, OCR, object detection
├── Tools/           → 15+ ferramentas executáveis
├── Skills/          → Sistema de habilidades
├── Database/        → SQLite + Vector store
├── Security/        → Permissões granulares
├── Embeddings/      → Busca semântica local
└── Networking/      → Modo offline-first

HermesUI/
├── Chat/            → Conversa, bolhas, welcome
├── VoiceUI/         → Interface de voz
├── Settings/        → Ajustes, modelos, permissões
├── MemoryUI/        → Explorador de memória
└── Developer/       → Debug, console, testador
```

---

## 🧠 Sistema de Memória (CMS)

O coração do Hermes. Quatro camadas:

1. **Conversation Buffer** — últimas 30 mensagens (rápido)
2. **Working Memory** — objetivos atuais, projetos, pessoas
3. **Long Term Memory** — SQLite persistente
4. **Semantic Memory** — embeddings + banco vetorial

A consolidação noturna organiza, remove redundâncias e gera reflexões automaticamente.

---

## 🤖 Modelos Suportados

| Modelo | Tamanho | Contexto | Ideal para |
|--------|---------|----------|------------|
| Qwen 3 4B Q4 | ~2.5GB | 32K tokens | Uso geral, português |
| Qwen 3 1.5B Q4 | ~1GB | 32K tokens | Rápido, conversas |
| Gemma 3 4B Q4 | ~2.5GB | 8K tokens | Balanceado |
| Phi 4 Mini Q4 | ~1.5GB | 16K tokens | Tarefas rápidas |

---

## 🚀 Como Executar

### Pré-requisitos
- macOS 14+ com Xcode 15+
- iPhone/iPad com iOS 17+ (ou simulador)
- Apple Silicon (M1+) para melhor performance MLX

### Build & Run

```bash
# Clonar o projeto
git clone https://github.com/johnathan/HermesMobile.git
cd HermesMobile

# Abrir no Xcode
xed .

# Selecionar target HermesApp e Build (Cmd+R)
```

### Swift Package Manager

O projeto usa SPM. As dependências (**mlx-swift**, **SQLite.swift**, **AsyncAlgorithms**) são resolvidas automaticamente.

---

## 📂 Estrutura do Projeto

```
HermesMobile/
├── Package.swift
├── README.md
├── ROADMAP.md
├── CHANGELOG.md
├── LICENSE
├── Sources/
│   ├── HermesCore/       → Framework principal
│   ├── HermesUI/         → Interface SwiftUI
│   └── HermesApp/        → Entry point (@main)
├── Tests/
│   └── HermesCoreTests/
├── Docs/                 → Documentação viva
└── Resources/
    └── Models/           → Modelos baixados
```

---

## 🛣️ Roadmap

### MVP (v1.0)
- [x] Chat com streaming
- [x] Memória persistente (SQLite)
- [x] LLM local (MLX)
- [x] Voz (STT + TTS)
- [x] Câmera e fotos
- [x] OCR local
- [x] 15+ ferramentas
- [x] Permissões granulares
- [x] Modo offline

### v2.0
- [ ] Cognitive Memory System completo
- [ ] Consolidação noturna automática
- [ ] Motor de Reflexão (detecção de padrões)
- [ ] Knowledge Graph
- [ ] Skills Marketplace
- [ ] Siri Shortcuts
- [ ] Widgets
- [ ] Dynamic Island integration
- [ ] iCloud sync (criptografado)

### v3.0
- [ ] Hermes Cloud (opcional)
- [ ] Multi-agent
- [ ] API pública para devs
- [ ] Plugins de terceiros

---

## 🔒 Privacidade

- **Offline-first**: 100% funcional sem internet
- **Dados no dispositivo**: nada sai sem sua permissão
- **Permissões granulares**: cada ferramenta pede permissão individual
- **Criptografia**: dados em repouso criptografados
- **Auto-revogação**: permissões não usadas expiram

---

## 📄 Licença

MIT License — veja [LICENSE](LICENSE) para detalhes.

---

## 🙏 Créditos

- [Nous Research](https://nousresearch.com/) — Hermes Agent original
- [MLX Community](https://github.com/ml-explore) — MLX Swift framework
- [OpenAI](https://openai.com/) — Inspiração de design de interface

---

*Construído com ❤️ por Johnathan Souza para seu iPhone 16 Pro Max.*
