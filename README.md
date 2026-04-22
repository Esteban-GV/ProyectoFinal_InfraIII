# 🛒 NexShop — E-Commerce Platform
### Proyecto Final — Infraestructura III | Universidad ICESI

[![AWS](https://img.shields.io/badge/AWS-CloudFormation-orange)](https://aws.amazon.com/cloudformation/)
[![Node.js](https://img.shields.io/badge/Node.js-18.x-green)](https://nodejs.org/)
[![MySQL](https://img.shields.io/badge/MySQL-8.0-blue)](https://www.mysql.com/)

---

## 📐 Arquitectura

```
Internet ──► [ALB] ──► [EC2 App x2 (Node.js/Express)] ──► [RDS MySQL]
               │
               └── [Bastion Host] (acceso SSM)
                   [CloudWatch + SNS] (monitoreo)
```

## 🗂 Estructura del Repositorio

```
ProyectoFinal_InfraIII/
├── infrastructure/
│   └── main-stack.yaml     ← Template CloudFormation completo
├── scripts/
│   └── deploy.sh           ← Script de despliegue
├── docs/
│   └── guia-completa.md    ← Guía paso a paso
└── app/                    ← Código de la aplicación (Fase 2)
```

## 🚀 Despliegue Rápido

1. Inicia sesión en el Sandbox de AWS Academy.
2. Ve a **CloudFormation** → **Create Stack**.
3. Sube `infrastructure/main-stack.yaml`.
4. Completa los parámetros (contraseña BD, email de alertas).
5. Espera ~20 minutos.
6. La URL del ALB aparece en los **Outputs** del stack.

> **Guía completa detallada:** ver `docs/guia-completa.md`

## 🔧 Stack Tecnológico

| Capa | Tecnología |
|------|-----------|
| Infraestructura | AWS CloudFormation |
| Red | VPC + ALB + NAT Gateway |
| Cómputo | EC2 t2.micro + Auto Scaling |
| Base de datos | RDS MySQL 8.0 (db.t3.micro) |
| Backend | Node.js 18 + Express.js + Sequelize |
| Monitoreo | CloudWatch + SNS |
| Acceso | SSM Session Manager |

## 👨‍🎓 Información del Proyecto

- **Materia:** Infraestructura III
- **Docente:** Ing. Mario German Castillo Ramirez
- **Universidad:** ICESI

---
*NexShop — Plataforma de comercio electrónico escalable en AWS*
