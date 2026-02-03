#!/usr/bin/env python3
import subprocess
import sys
import ipaddress
import os

OCCUPIED_NETWORKS_FILE = 'occupied_networks.txt'

def run_terraform_init():
    """Выполняет terraform init"""
    print("Выполнение terraform init...")
    try:
        result = subprocess.run(['terraform', 'init'], 
                              capture_output=True, 
                              text=True, 
                              check=True)
        print("terraform init выполнен успешно")
        return True
    except subprocess.CalledProcessError as e:
        print(f"Ошибка при выполнении terraform init: {e}")
        if e.stderr:
            print(f"Stderr: {e.stderr}")
        return False

def run_terraform_import():
    """Выполняет импорт существующего ресурса vcd_lb_virtual_server.simpleone_https"""
    print("Импорт существующего ресурса vcd_lb_virtual_server.simpleone_https...")
    
    import_command = [
        'terraform', 'import', 
        'vcd_lb_virtual_server.simpleone_https',
        'terraform_test.terraform_test-vDC.terraform_test-edge.simpleone-https'
    ]
    
    try:
        subprocess.run(import_command, check=True)
        print("Импорт ресурса выполнен успешно")
        return True
    except subprocess.CalledProcessError as e:
        print(f"Ошибка при импорте ресурса: {e}")
        # Продолжаем выполнение, даже если импорт не удался
        # (возможно, ресурс уже импортирован или не существует)
        return False

def read_occupied_networks():
    """Читает занятые сети из файла и нормализует их формат"""
    try:
        with open(OCCUPIED_NETWORKS_FILE, 'r') as f:
            networks = []
            for line in f:
                line = line.strip()
                if line:
                    try:
                        # Нормализуем формат CIDR (убираем host bits)
                        network = ipaddress.IPv4Network(line, strict=False)
                        networks.append(str(network))
                    except ValueError as e:
                        print(f"Предупреждение: некорректный CIDR '{line}': {e}")
            return networks
    except FileNotFoundError:
        return []

def write_occupied_network(network_cidr):
    """Записывает новую занятую сеть в файл в нормализованном формате"""
    try:
        # Нормализуем формат перед записью
        normalized = str(ipaddress.IPv4Network(network_cidr, strict=False))
        with open(OCCUPIED_NETWORKS_FILE, 'a') as f:
            f.write(normalized + '\n')
        return normalized
    except ValueError as e:
        print(f"Ошибка: некорректный CIDR '{network_cidr}': {e}")
        raise

def find_available_network():
    """Находит доступную подсеть /24 в диапазоне 172.16.0.0/16"""
    occupied = read_occupied_networks()
    occupied_ips = [ipaddress.IPv4Network(net) for net in occupied]
    
    # Перебираем возможные подсети /24 в диапазоне 172.16.0.0/16
    for i in range(1, 255):
        candidate = ipaddress.IPv4Network(f'172.16.{i}.0/24')
        
        # Проверяем, не пересекается ли кандидат с занятыми сетями
        if not any(candidate.overlaps(occupied) for occupied in occupied_ips):
            return str(candidate)
    
    raise Exception("Не найдено доступных подсетей /24 в диапазоне 172.16.0.0/16")

def run_terraform_apply(vapp_name, network_cidr):
    """Запускает terraform apply с указанными переменными и возвращает статус"""
    cmd = [
        'terraform', 'apply',
        '-var', f'vapp_name={vapp_name}',
        '-var', f'network_cidr={network_cidr}',
        '-auto-approve'
    ]
    
    try:
        subprocess.run(cmd, check=True)
        print(f"\nTerraform apply успешно завершен!")
        print(f"Создана vApp: {vapp_name}")
        print(f"Использована сеть: {network_cidr}")
        return True
    except subprocess.CalledProcessError as e:
        print(f"Ошибка при выполнении terraform apply: {e}")
        return False

def normalize_existing_networks():
    """Нормализует существующие записи в файле занятых сетей"""
    try:
        networks = []
        with open(OCCUPIED_NETWORKS_FILE, 'r') as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        network = ipaddress.IPv4Network(line, strict=False)
                        networks.append(str(network))
                    except ValueError as e:
                        print(f"Предупреждение: пропускаем некорректный CIDR '{line}': {e}")
        
        # Перезаписываем файл с нормализованными данными
        with open(OCCUPIED_NETWORKS_FILE, 'w') as f:
            for network in networks:
                f.write(network + '\n')
        
        print(f"Файл занятых сетей нормализован. Сохранено {len(networks)} сетей.")
        
    except FileNotFoundError:
        print("Файл занятых сетей не найден, будет создан новый при необходимости.")

def check_terraform_files():
    """Проверяет наличие необходимых Terraform файлов"""
    required_files = ['main.tf', 'variables.tf', 'outputs.tf', 'provider.tf']
    missing_files = []
    
    for file in required_files:
        if not os.path.exists(file):
            missing_files.append(file)
    
    if missing_files:
        print(f"Ошибка: отсутствуют необходимые Terraform файлы: {', '.join(missing_files)}")
        return False
    
    return True

def main():
    if len(sys.argv) != 2:
        print("Использование: python script.py <vapp_name>")
        sys.exit(1)
    
    vapp_name = sys.argv[1]
    
    print(f"Подготовка к развертыванию vApp: {vapp_name}")
    
    # Проверяем наличие необходимых файлов
    if not check_terraform_files():
        sys.exit(1)
    
    try:
        # Нормализуем существующие записи
        normalize_existing_networks()
        
        # Выполняем terraform init
        if not run_terraform_init():
            print("Не удалось выполнить terraform init. Прерывание выполнения.")
            sys.exit(1)
        
        # Выполняем импорт существующего ресурса
        run_terraform_import()
        
        # Находим доступную сеть
        network_cidr = find_available_network()
        print(f"Найдена доступная сеть: {network_cidr}")
        
        # Запускаем terraform apply
        print("Запуск terraform apply...")
        success = run_terraform_apply(vapp_name, network_cidr)
        
        # Записываем сеть в файл только после успешного создания инфраструктуры
        if success:
            normalized_cidr = write_occupied_network(network_cidr)
            print(f"Сеть {normalized_cidr} записана в файл занятых сетей")
        else:
            print("Сеть не была записана в файл занятых сетей из-за ошибки создания инфраструктуры")
        
    except Exception as e:
        print(f"Ошибка: {e}")
        sys.exit(1)

if __name__ == "__main__":
    main()