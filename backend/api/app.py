from flask import Flask, request, jsonify
from transformers import AutoTokenizer, AutoModelForCausalLM, pipeline
import torch
import json
import re

app = Flask(__name__)

print("🚀 Iniciando servidor con IA...")
print("📦 Cargando modelo de análisis de código...")

# Usar GPT-2 pequeño - Mejor para análisis de texto
MODEL_NAME = "distilgpt2"  # 82M params, ~330 MB, rápido

try:
    tokenizer = AutoTokenizer.from_pretrained(MODEL_NAME, padding_side='left')
    if tokenizer.pad_token is None:
        tokenizer.pad_token = tokenizer.eos_token
    
    model = AutoModelForCausalLM.from_pretrained(MODEL_NAME)
    model.eval()
    
    # Crear pipeline de generación
    generator = pipeline(
        'text-generation',
        model=model,
        tokenizer=tokenizer,
        device=-1  # CPU
    )
    
    print("✅ Modelo de IA cargado exitosamente")
    print(f"📊 Modelo: {MODEL_NAME}")
except Exception as e:
    print(f"❌ Error cargando modelo: {e}")
    generator = None


def analyze_with_ai(terraform_code):
    """
    Analiza código Terraform usando IA generativa
    """
    if generator is None:
        print("⚠️ IA no disponible")
        return static_analysis(terraform_code)
    
    try:
        # Crear prompt estructurado
        prompt = f"""### Terraform Security Analysis

Code snippet:
{terraform_code[:800]}

Security issues found:
1."""

        print("🤖 Generando análisis con IA...")
        
        # Generar con el modelo
        result = generator(
            prompt,
            max_new_tokens=150,
            num_return_sequences=1,
            temperature=0.7,
            do_sample=True,
            top_p=0.9,
            repetition_penalty=1.2,
            pad_token_id=tokenizer.eos_token_id
        )
        
        generated = result[0]['generated_text']
        
        # Extraer solo lo nuevo (después del prompt)
        ai_analysis = generated[len(prompt):].strip()
        
        print(f"📝 IA generó: {ai_analysis[:200]}...")
        
        # Análisis estático base
        base_analysis = static_analysis(terraform_code)
        
        # Procesar respuesta de IA
        ai_insights = extract_issues_from_ai(ai_analysis, terraform_code)
        
        # Agregar insights de IA en TODAS las categorías
        if ai_insights['security']:
            for issue in ai_insights['security']:
                base_analysis['security_issues'].insert(0, f"🤖 {issue}")
        
        if ai_insights['violations']:
            for violation in ai_insights['violations']:
                base_analysis['violations'].insert(0, f"🤖 {violation}")
        
        if ai_insights['recommendations']:
            for rec in ai_insights['recommendations']:
                base_analysis['recommendations'].insert(0, f"🤖 {rec}")
        
        return base_analysis
        
    except Exception as e:
        print(f"❌ Error en IA: {e}")
        return static_analysis(terraform_code)


def extract_issues_from_ai(ai_text, original_code):
    """
    Extrae problemas de seguridad, violaciones y recomendaciones mencionados por la IA
    """
    ai_security = []
    ai_violations = []
    ai_recommendations = []
    
    ai_lower = ai_text.lower()
    code_lower = original_code.lower()
    
    # === ISSUES DE SEGURIDAD ===
    security_checks = [
        (['password', 'secret', 'credential', 'key', 'hardcode'], 
         'password' in code_lower or 'secret' in code_lower,
         'AI detected: Potential hardcoded credentials in configuration'),
        
        (['public', 'open', 'exposed', '0.0.0.0', 'internet'],
         '0.0.0.0/0' in original_code or 'public' in code_lower,
         'AI detected: Overly permissive network access rules'),
        
        (['encrypt', 'unencrypt', 'plain', 'security'],
         'encrypt' not in code_lower and ('db' in code_lower or 's3' in code_lower),
         'AI detected: Missing encryption for sensitive data'),
        
        (['vulnerab', 'risk', 'attack', 'exploit'],
         True,
         'AI detected: Potential security vulnerabilities in architecture'),
    ]
    
    for keywords, condition, message in security_checks:
        if any(kw in ai_lower for kw in keywords) and condition:
            ai_security.append(message)
    
    # === VIOLACIONES DE BEST PRACTICES ===
    bp_checks = [
        (['tag', 'label', 'metadata', 'organize'],
         'tags' not in code_lower or code_lower.count('tags') < 2,
         'AI detected: Inadequate resource tagging for management'),
        
        (['backup', 'snapshot', 'recovery', 'disaster'],
         'backup' not in code_lower and 'db' in code_lower,
         'AI detected: Missing disaster recovery strategy'),
        
        (['high availability', 'ha', 'multi-az', 'redundan', 'failover'],
         'multi_az' not in code_lower and 'aws_db' in code_lower,
         'AI detected: No high availability configuration'),
        
        (['version', 'immutab', 'history'],
         'versioning' not in code_lower and 's3' in code_lower,
         'AI detected: S3 bucket without versioning enabled'),
        
        (['module', 'reusab', 'dry', 'organize'],
         'module' not in code_lower and len(original_code) > 500,
         'AI detected: Code not organized into reusable modules'),
        
        (['monitor', 'alarm', 'alert', 'cloudwatch'],
         'cloudwatch' not in code_lower and 'alarm' not in code_lower,
         'AI detected: Insufficient monitoring configuration'),
    ]
    
    for keywords, condition, message in bp_checks:
        if any(kw in ai_lower for kw in keywords) and condition:
            ai_violations.append(message)
    
    # === RECOMENDACIONES ===
    rec_checks = [
        (['should', 'recommend', 'suggest', 'consider', 'improve'],
         'secret' in code_lower or 'password' in code_lower,
         'AI recommends: Migrate credentials to AWS Secrets Manager'),
        
        (['should', 'recommend', 'suggest', 'best practice'],
         'encrypt' not in code_lower,
         'AI recommends: Enable encryption at rest for all data stores'),
        
        (['should', 'recommend', 'multi', 'availability'],
         code_lower.count('availability_zone') <= 1,
         'AI recommends: Deploy across multiple availability zones'),
        
        (['should', 'recommend', 'tag', 'label'],
         'tags' not in code_lower,
         'AI recommends: Implement comprehensive tagging strategy'),
        
        (['should', 'recommend', 'private', 'subnet'],
         'public' in code_lower and 'subnet' in code_lower,
         'AI recommends: Use private subnets for sensitive resources'),
    ]
    
    for keywords, condition, message in rec_checks:
        if any(kw in ai_lower for kw in keywords) and condition:
            ai_recommendations.append(message)
    
    return {
        'security': ai_security[:2],  # Top 2 security insights
        'violations': ai_violations[:2],  # Top 2 BP violations
        'recommendations': ai_recommendations[:2]  # Top 2 recommendations
    }


def static_analysis(code):
    """
    Análisis estático robusto
    """
    issues = []
    violations = []
    recommendations = []
    
    code_lower = code.lower()
    security_score = 100
    bp_score = 100
    
    # SEGURIDAD
    
    # Credenciales
    if any(term in code_lower for term in ['password', 'secret_key', 'access_key', 'api_key']) and '=' in code:
        issues.append("🔴 CRITICAL: Hardcoded credentials detected")
        security_score -= 25
    
    # Security groups
    if '0.0.0.0/0' in code:
        count = code.count('0.0.0.0/0')
        issues.append(f"🔴 CRITICAL: Unrestricted access (0.0.0.0/0) - {count} instance(s)")
        security_score -= 20
    
    # Público
    if 'publicly_accessible = true' in code:
        issues.append("🔴 HIGH: Publicly accessible resource")
        security_score -= 15
    
    if 'public-read' in code:
        issues.append("🔴 HIGH: S3 bucket with public-read ACL")
        security_score -= 15
    
    # Cifrado
    if 'storage_encrypted = false' in code:
        issues.append("⚠️ MEDIUM: Encryption disabled")
        security_score -= 12
    
    if ('aws_db_instance' in code or 'aws_ebs' in code) and 'encrypted' not in code_lower:
        issues.append("⚠️ MEDIUM: No encryption for storage")
        security_score -= 10
    
    # IMDSv2
    if 'aws_instance' in code and 'metadata_options' not in code:
        issues.append("⚠️ LOW: Missing IMDSv2 configuration")
        security_score -= 5
    
    # BEST PRACTICES
    
    tag_count = code.count('tags')
    resource_count = code.count('resource "')
    
    if tag_count == 0:
        violations.append("Missing resource tags")
        bp_score -= 20
    elif tag_count < resource_count * 0.5:
        violations.append("Insufficient tagging")
        bp_score -= 15
    
    if 'aws_db_instance' in code:
        if 'multi_az = false' in code:
            violations.append("Multi-AZ disabled")
            bp_score -= 18
        elif 'multi_az' not in code_lower:
            violations.append("No Multi-AZ config")
            bp_score -= 12
    
    if 'aws_s3_bucket' in code and 'versioning' not in code_lower:
        violations.append("S3 versioning disabled")
        bp_score -= 12
    
    if 'aws_db_instance' in code and 'backup_retention' not in code:
        violations.append("No backup policy")
        bp_score -= 15
    
    az_count = code.count('availability_zone')
    if az_count == 1:
        violations.append("Single AZ (no HA)")
        bp_score -= 15
    
    # RECOMENDACIONES
    if len(issues) > 0:
        recommendations.append("🔒 Use AWS Secrets Manager")
        recommendations.append("🛡️ Apply least-privilege rules")
    
    if '0.0.0.0/0' in code:
        recommendations.append("🌐 Use private subnets")
    
    if 'encrypted' not in code_lower:
        recommendations.append("🔐 Enable encryption at rest")
    
    if bp_score < 85:
        recommendations.append("📋 Implement tagging strategy")
    
    if az_count <= 1:
        recommendations.append("🌍 Deploy multi-AZ")
    
    recommendations.append("📊 Enable CloudWatch monitoring")
    
    overall = int((security_score * 0.6) + (bp_score * 0.4))
    
    return {
        'overall_score': max(0, min(100, overall)),
        'security_score': max(0, min(100, security_score)),
        'security_issues': issues if issues else ['✅ No obvious issues'],
        'best_practices_score': max(0, min(100, bp_score)),
        'violations': violations if violations else ['✅ Following practices'],
        'recommendations': recommendations
    }


@app.route('/health', methods=['GET'])
def health():
    return jsonify({
        'status': 'healthy',
        'ai_enabled': generator is not None
    })


@app.route('/analyze', methods=['POST'])
def analyze():
    try:
        data = request.get_json()
        
        if not data or 'code' not in data:
            return jsonify({'error': 'Missing code'}), 400
        
        code = data['code']
        
        if len(code) < 10:
            return jsonify({'error': 'Code too short'}), 400
        
        print(f"📥 Analyzing {len(code)} chars...")
        
        result = analyze_with_ai(code)
        
        print(f"✅ Done: {result['overall_score']}/100")
        
        return jsonify(result), 200
        
    except Exception as e:
        print(f"❌ Error: {e}")
        return jsonify({
            'error': str(e),
            'overall_score': 0,
            'security_issues': ['Analysis error'],
            'violations': [],
            'recommendations': []
        }), 500


if __name__ == '__main__':
    print("\n" + "="*50)
    print("🤖 TF-Inspector with AI")
    print("="*50)
    print("✅ Ready on port 8000")
    print("="*50 + "\n")
    app.run(host='0.0.0.0', port=8000, debug=False)