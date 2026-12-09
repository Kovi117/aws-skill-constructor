---
tags:
  - project/aws-skill-constructor
  - docs/tutor
---
# Tutor AWS (Ollama)

Tutor local del curso construido sobre `qwen3.5:4b` con el protocolo definido en `Modelfile`.

## Qué hace

- Entrega un laboratorio a la vez y no desbloquea el siguiente sin aprobar el anterior (70/100).
- Exige evidencia literal de comandos, no descripciones.
- Corrige con rúbrica (40 funcional, 25 buenas prácticas, 20 concepto, 15 documentación).
- Explica con analogías, diagramas ASCII o mermaid, tablas y mini-quizzes.

## Reconstruirlo

```powershell
ollama create aws-tutor -f tutor/Modelfile
```

## Usarlo

```powershell
ollama run aws-tutor
# dentro del chat: iniciar
```

Para una consulta puntual sin abrir el chat:

```powershell
ollama run aws-tutor "Explícame la diferencia entre EC2 y Lambda con un diagrama"
```

> Conexiones: [[AWS Skill constructor]] · [[PLAN]] · [[labs/00-setup/README|Lab 0]]
