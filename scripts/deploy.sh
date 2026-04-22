#!/bin/bash
# =============================================================================
# deploy.sh — Script de despliegue de NexShop en AWS CloudFormation
# Uso: ./scripts/deploy.sh [create|update|delete|status]
# =============================================================================

set -e

# ─── Configuración ────────────────────────────────────────────────────────────
STACK_NAME="nexshop-stack"
TEMPLATE_FILE="infrastructure/main-stack.yaml"
REGION="us-east-1"

# Colores para la salida
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_header() { echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; echo -e "${BLUE}  $1${NC}"; echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }
print_ok()     { echo -e "${GREEN}  ✅ $1${NC}"; }
print_warn()   { echo -e "${YELLOW}  ⚠️  $1${NC}"; }
print_err()    { echo -e "${RED}  ❌ $1${NC}"; }
print_info()   { echo -e "  ℹ️  $1"; }

# ─── Función: Validar prerequisitos ───────────────────────────────────────────
validate() {
  print_header "Validando prerequisitos"
  command -v aws &>/dev/null  && print_ok "AWS CLI instalado" || { print_err "AWS CLI no encontrado. Instala con: pip install awscli"; exit 1; }
  [ -f "$TEMPLATE_FILE" ]     && print_ok "Template $TEMPLATE_FILE encontrado" || { print_err "No se encuentra $TEMPLATE_FILE"; exit 1; }
  
  aws sts get-caller-identity --region "$REGION" &>/dev/null \
    && print_ok "Credenciales AWS válidas" \
    || { print_err "Credenciales AWS inválidas o expiradas. Reinicia la sesión del Sandbox."; exit 1; }
}

# ─── Función: Validar el template YAML ────────────────────────────────────────
validate_template() {
  print_header "Validando template CloudFormation"
  aws cloudformation validate-template \
    --template-body file://$TEMPLATE_FILE \
    --region "$REGION" &>/dev/null \
    && print_ok "Template YAML válido" \
    || { print_err "El template tiene errores de sintaxis. Revisa el YAML."; exit 1; }
}

# ─── Función: Crear el stack ───────────────────────────────────────────────────
create_stack() {
  print_header "Creando Stack: $STACK_NAME"
  
  # Solicitar parámetros al usuario
  read -p "  DB Password (mínimo 8 caracteres): " -s DB_PASSWORD; echo
  read -p "  Email para alertas: " NOTIFICATION_EMAIL
  
  print_info "Iniciando creación del stack..."
  print_warn "Tiempo estimado: 15-25 minutos (RDS tarda bastante)"
  
  aws cloudformation create-stack \
    --stack-name "$STACK_NAME" \
    --template-body file://$TEMPLATE_FILE \
    --parameters \
      ParameterKey=EnvironmentName,ParameterValue=nexshop \
      ParameterKey=DBUsername,ParameterValue=nexshopadmin \
      ParameterKey=DBPassword,ParameterValue="$DB_PASSWORD" \
      ParameterKey=DBName,ParameterValue=nexshop_db \
      ParameterKey=NotificationEmail,ParameterValue="$NOTIFICATION_EMAIL" \
      ParameterKey=AsgMinInstances,ParameterValue=1 \
      ParameterKey=AsgDesiredInstances,ParameterValue=2 \
      ParameterKey=AsgMaxInstances,ParameterValue=6 \
    --capabilities CAPABILITY_IAM CAPABILITY_NAMED_IAM \
    --tags Key=Project,Value=NexShop Key=Course,Value=InfraIII \
    --region "$REGION"
  
  print_ok "Stack enviado a CloudFormation. Esperando creación..."
  wait_for_stack "CREATE_COMPLETE"
}

# ─── Función: Actualizar el stack ─────────────────────────────────────────────
update_stack() {
  print_header "Actualizando Stack: $STACK_NAME"
  
  aws cloudformation update-stack \
    --stack-name "$STACK_NAME" \
    --template-body file://$TEMPLATE_FILE \
    --capabilities CAPABILITY_IAM CAPABILITY_NAMED_IAM \
    --region "$REGION" \
    && print_ok "Actualización enviada" \
    || print_warn "No hay cambios que actualizar"
  
  wait_for_stack "UPDATE_COMPLETE"
}

# ─── Función: Ver el estado del stack ─────────────────────────────────────────
status() {
  print_header "Estado del Stack: $STACK_NAME"
  
  STACK_STATUS=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --region "$REGION" \
    --query "Stacks[0].StackStatus" \
    --output text 2>/dev/null || echo "NO_EXISTE")
  
  echo -e "  Estado: ${YELLOW}$STACK_STATUS${NC}"
  
  if [ "$STACK_STATUS" = "CREATE_COMPLETE" ] || [ "$STACK_STATUS" = "UPDATE_COMPLETE" ]; then
    print_header "Outputs del Stack"
    aws cloudformation describe-stacks \
      --stack-name "$STACK_NAME" \
      --region "$REGION" \
      --query "Stacks[0].Outputs[*].[OutputKey,OutputValue]" \
      --output table
  fi
}

# ─── Función: Esperar a que el stack termine ──────────────────────────────────
wait_for_stack() {
  TARGET_STATUS="$1"
  print_info "Esperando estado: $TARGET_STATUS"
  print_info "Puedes presionar Ctrl+C y verificar en la consola de AWS"
  
  aws cloudformation wait stack-${TARGET_STATUS//_complete/-complete} \
    --stack-name "$STACK_NAME" \
    --region "$REGION" \
    && print_ok "Stack alcanzó el estado: $TARGET_STATUS" \
    || { print_err "El stack falló. Ve a CloudFormation → Events para ver el error."; exit 1; }
  
  status
}

# ─── Función: Eliminar el stack ───────────────────────────────────────────────
delete_stack() {
  print_header "Eliminando Stack: $STACK_NAME"
  print_warn "ATENCIÓN: Esto eliminará TODOS los recursos de NexShop."
  read -p "  ¿Estás seguro? (escribe 'SI' para confirmar): " CONFIRM
  
  if [ "$CONFIRM" = "SI" ]; then
    aws cloudformation delete-stack --stack-name "$STACK_NAME" --region "$REGION"
    print_ok "Eliminación iniciada. Espera ~5 minutos."
    aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME" --region "$REGION"
    print_ok "Stack eliminado completamente."
  else
    print_warn "Eliminación cancelada."
  fi
}

# ─── Punto de entrada principal ───────────────────────────────────────────────
ACTION="${1:-help}"

validate

case "$ACTION" in
  create)  validate_template; create_stack ;;
  update)  validate_template; update_stack ;;
  status)  status ;;
  delete)  delete_stack ;;
  *)
    echo ""
    echo "  Uso: $0 [create|update|status|delete]"
    echo ""
    echo "  create  → Crea el stack por primera vez"
    echo "  update  → Actualiza el stack con cambios en el template"
    echo "  status  → Muestra el estado actual y los outputs"
    echo "  delete  → Elimina todos los recursos del stack"
    echo ""
    ;;
esac
