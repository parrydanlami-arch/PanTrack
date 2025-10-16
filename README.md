
## Overview

PanTrack is a decentralized pandemic tracking system built on Stacks blockchain using Clarity smart contracts. The system provides automated quarantine alerts, contact tracing, and health status monitoring while maintaining privacy and security.

## System Architecture

The PanTrack system consists of two main smart contracts:

1. **pandemic-tracker.clar** - Core tracking functionality
2. **alert-system.clar** - Automated alert and notification management

## Features

### Core Functionality
- **Individual Registration**: Citizens can register with unique health IDs
- **Health Status Tracking**: Monitor infection status, recovery, and vaccination records
- **Contact Tracing**: Record and track close contacts between individuals
- **Quarantine Management**: Automatic quarantine period calculation and enforcement
- **Risk Assessment**: Calculate exposure risk based on contact history

### Alert System
- **Automated Notifications**: Real-time alerts for exposure and quarantine requirements
- **Risk Level Alerts**: Graduated alert system based on exposure risk
- **Quarantine Reminders**: Automated reminders for quarantine compliance
- **Health Authority Integration**: Interface for health officials to manage alerts

## Contract Details

### pandemic-tracker.clar
- Manages individual health records and status
- Handles contact tracing and exposure calculations
- Implements quarantine logic and duration management
- Provides risk assessment algorithms

### alert-system.clar
- Manages alert creation and distribution
- Handles notification preferences and delivery
- Implements alert prioritization and escalation
- Provides reporting and analytics functionality

## Data Privacy

- All personal health information is encrypted on-chain
- Only authorized health officials can access sensitive data
- Individuals maintain control over their health data sharing preferences
- Contact tracing data is automatically anonymized after quarantine periods

## Getting Started

### Prerequisites
- Clarinet development environment
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd PanTrack

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to local devnet
clarinet integrate
```

### Usage

1. **Register Individual**: Call `register-individual` with unique health ID
2. **Update Health Status**: Use `update-health-status` to report infections/recoveries
3. **Record Contact**: Call `record-contact` to log interactions between individuals
4. **Check Quarantine Status**: Use `get-quarantine-status` to verify current requirements
5. **Set Alert Preferences**: Configure notification preferences via alert system

## API Reference

### Core Functions

#### pandemic-tracker.clar
- `register-individual(health-id, personal-info)` - Register new individual
- `update-health-status(health-id, status, timestamp)` - Update infection status
- `record-contact(health-id-1, health-id-2, contact-time, duration, risk-level)` - Log contact
- `calculate-quarantine-period(health-id)` - Determine quarantine requirements
- `get-exposure-risk(health-id)` - Calculate current risk level

#### alert-system.clar
- `create-alert(health-id, alert-type, message, priority)` - Generate new alert
- `set-notification-preferences(health-id, preferences)` - Configure alert settings
- `get-active-alerts(health-id)` - Retrieve current alerts
- `acknowledge-alert(health-id, alert-id)` - Mark alert as read
- `generate-exposure-alert(health-id, exposure-details)` - Create exposure notification

## Testing

The system includes comprehensive test suites covering:
- Individual registration and management
- Health status updates and validation
- Contact tracing accuracy
- Quarantine period calculations
- Alert generation and delivery
- Privacy and security measures

## Security Considerations

- All functions include proper authorization checks
- Health data is encrypted and access-controlled
- Contact tracing data has automatic expiration
- Alert system prevents spam and unauthorized access
- Regular security audits and updates

## Contributing

Please read our contributing guidelines before submitting pull requests.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions or support, please contact the development team.

---

Built with ❤️ for public health and blockchain innovation.