import json
import os
import requests
from typing import Dict

# URL de tu EC2
EC2_API_URL = os.environ.get('EC2_API_URL', 'http://ec2-44-201-210-111.compute-1.amazonaws.com:8000/analyze')

def lambda_handler(event, context):
    """
    Main Lambda handler - Recibe código Terraform directo
    """
    print("=== LAMBDA INICIADO ===")
    
    try:
        # Parse request body
        body = json.loads(event.get('body', '{}'))
        
        if 'code' not in body:
            return error_response('No code provided', 400)
        
        terraform_code = body['code']
        
        if not terraform_code or len(terraform_code) < 10:
            return error_response('Code too short or empty', 400)
        
        print(f"Código recibido: {len(terraform_code)} caracteres")
        
        # Send to EC2 API for analysis
        print(f"Enviando a EC2 API: {EC2_API_URL}")
        analysis = call_ec2_api(terraform_code)
        
        print(f"✅ Análisis recibido: Score {analysis.get('overall_score')}")
        
        # Return results
        return {
            'statusCode': 200,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Headers': 'Content-Type',
                'Access-Control-Allow-Methods': 'POST, OPTIONS'
            },
            'body': json.dumps(analysis)
        }
        
    except Exception as e:
        print(f"❌ ERROR: {str(e)}")
        import traceback
        print(traceback.format_exc())
        return error_response(str(e), 500)


def call_ec2_api(terraform_code: str) -> Dict:
    """
    Llama a la API en EC2 para análisis
    """
    try:
        response = requests.post(
            EC2_API_URL,
            json={'code': terraform_code},
            timeout=60
        )
        
        if response.status_code == 200:
            return response.json()
        else:
            print(f"EC2 API error: {response.status_code} - {response.text}")
            return {
                'overall_score': 0,
                'security_score': 0,
                'security_issues': [f'API Error: {response.status_code}'],
                'best_practices_score': 0,
                'violations': ['Unable to analyze'],
                'recommendations': ['Check EC2 API connection']
            }
    
    except requests.exceptions.Timeout:
        print("EC2 API timeout")
        return {
            'overall_score': 0,
            'security_issues': ['Analysis timeout'],
            'violations': ['Request took too long'],
            'recommendations': ['Try with smaller Terraform code']
        }
    
    except Exception as e:
        print(f"Error calling EC2 API: {str(e)}")
        return {
            'overall_score': 0,
            'security_issues': [f'Connection error: {str(e)}'],
            'violations': ['Unable to reach analysis service'],
            'recommendations': ['Check EC2 instance is running and accessible']
        }


def error_response(message: str, status_code: int):
    """
    Generate error response
    """
    return {
        'statusCode': status_code,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        'body': json.dumps({'error': message})
    }